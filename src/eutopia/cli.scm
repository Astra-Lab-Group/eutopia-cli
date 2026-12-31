;;; eutopia-cli — one task, one run, one output.
;;;
;;; Written from docs/reference/cli.md.
;;;
;;; The answer goes to standard output as the model produced it; progress and
;;; diagnostics go to standard error; the exit status says whether the task was
;;; answered, not whether the model was pleased.

(define-module (eutopia cli)
  #:use-module (eutopia agent-loop)
  #:use-module (ice-9 format)
  #:export (
            cli-run cli-progress cli-delta cli-arguments cli-main cli-set-locale!
            ;; keyword forms
            answer-port progress-port engine))

(define-syntax answer-port
  (syntax-rules () ((_ v) (list 'answer-port v))))
(define-syntax progress-port
  (syntax-rules () ((_ v) (list 'progress-port v))))
(define-syntax engine
  (syntax-rules () ((_ v) (list 'engine v))))

;;; A port's encoding is fixed when the port is opened, and Guile takes it from the locale
;;; the process was started with. A service manager that passes no LANG leaves the process
;;; on `ANSI_X3.4-1968`: every non-ASCII character written to a port — a session file, an
;;; event stream, a child's stdin — becomes `?`, and the text is gone before anything can
;;; read it back. The program knows what it speaks (UTF-8 on the wire, UTF-8 in a session
;;; file), so it sets the locale itself rather than depending on who started it.
(define (cli-set-locale!)
  "Put this process on a UTF-8 locale, whatever the environment says."
  (or (setlocale LC_ALL "C.UTF-8")
      (setlocale LC_ALL "en_US.utf8")
      (setlocale LC_ALL "en_US.UTF-8")
      (setlocale LC_ALL "")
      #t))

;; ---------------------------------------------------------------------------
;; Progress
;; ---------------------------------------------------------------------------

;; Progress is written where a caller who reads the terminal sees it and a caller
;; who pipes the answer does not. It is a procedure rather than a port so that a
;; run can report where it was without a port being passed down every frame.
;; The progress stream belongs to a run. A module-level port would make two concurrent
;; runs write to whichever port was set last. The name avoids `progress-port`, which is
;; the keyword form the contract is written in.
(define current-progress (make-parameter #f))

(define (cli-progress text)
  "Write a line of progress to the run's progress stream."
  (format (or (current-progress) (current-error-port)) "~a~%" text)
  (when (and (current-progress) (not (eq? (current-progress) (current-error-port))))
    (force-output (current-progress))))

;; ---------------------------------------------------------------------------
;; One run
;; ---------------------------------------------------------------------------

;; A surface showing text as it arrives writes pieces of one line, not one line per piece.
;; The piece goes to the progress stream: a piped consumer must receive the answer exactly once,
;; at the end, so a delta written to the answer stream would arrive twice.
(define (cli-delta text)
  "Write one piece of text as it arrives, without ending the line."
  (let ((port (or (current-progress) (current-error-port))))
    (display text port)
    (force-output port)))

;; What a run hands its sink: the text a model produced, and nothing else. A terminating event is
;; not text, and a tool call is for the transcript rather than for the reader watching a line.
(define (cli-event event)
  (when (and (pair? event) (eq? (car event) 'text) (pair? (cdr event)))
    (cli-delta (cadr event))))

(define (deliver answer port)
  "Write ANSWER to PORT exactly as produced: no header, no reformatting, no
   wrapping. A refusal is an answer like any other."
  (let ((text (cond ((string? answer) answer)
                    ((and (pair? answer) (eq? (car answer) 'refused))
                     (format #f "~a" (cadr answer)))
                    (else (format #f "~a" answer)))))
    (display text port)
    (force-output port)
    text))

(define* (cli-run task #:key (answer-port (current-output-port))
                  (progress-port (current-error-port)) (engine #f) (prompt #f))
  "Run one TASK and return the status of the answer.

   Zero means an answer was produced, non-zero that none was. The two are
   different questions: a refusal is an answer and exits zero, while a run that
   could not start produced nothing and exits non-zero."
  (unless (string? task)
    ;; A task that cannot be started is an error, not an empty run: an empty
    ;; answer is indistinguishable from a task the model declined to answer.
    (display "cli: no task given\n" progress-port)
    (force-output progress-port)
    1)
  ;; The progress stream is set for the run rather than passed down: a caller
  ;; reports progress from wherever it happens to be, and it should not have to
  ;; thread a port through every frame to do it.
  (parameterize ((current-progress progress-port)
                 (current-event-sink cli-event))
    (run-one-run task engine answer-port progress-port prompt)))

(define (run-one-run task engine answer-port progress-port prompt)
  (begin
    (if (not engine)
        (begin
          (display "cli: no engine is configured, so no run can start\n"
                   progress-port)
          (force-output progress-port)
          1)
        (let ((answer (catch #t (lambda () (engine task))
                             (lambda (key . args)
                               ;; The raise's arguments are not assumed to be a list with a
                               ;; first element: `(error "msg")` carries none.
                               (display (format #f "cli: the run could not start: ~a ~s~%"
                                                key args) progress-port)
                               (force-output progress-port)
                               'failed))))
          (cond
           ((eq? answer 'failed) 1)
           (else
            (deliver answer answer-port)
            0))))))

;; ---------------------------------------------------------------------------
;; The program (cli.md §Form in this release)
;; ---------------------------------------------------------------------------

(define (cli-arguments argv)
  "What the arguments say: an alist carrying `instance`, and `task` when the command line names
   one.

   cli.md: the deployment is named on the command line — its ipsitas document — and the form it
   runs in is that document's, not the launcher's. A task on the command line is a one-shot
   run; a command line naming no task asks the document for the surface it declares. Everything
   that is not the instance flag is the task, so a task word that looks like a flag stays a
   task. A flag this program does not know is reported rather than skipped, because skipping
   one changes which document runs, and the run would then answer from a document nobody
   named."
  (let walk ((rest argv) (instance #f) (words '()))
    (cond
     ((null? rest)
      (unless instance
        (throw 'cli-no-instance))
      (list (cons 'instance instance)
            (cons 'task (and (pair? words)
                             (string-join (reverse words) " ")))))
     ((string=? (car rest) "--instance")
      (if (and (pair? (cdr rest)) (not (string-prefix? "--" (cadr rest))))
          (walk (cddr rest) (cadr rest) words)
          (throw 'cli-no-instance)))
     ((string-prefix? "--" (car rest))
      (throw 'cli-unknown-argument (car rest)))
     (else (walk (cdr rest) instance (cons (car rest) words))))))

(define* (cli-main argv #:key (boot #f) (serve #f))
  "The program: parse the arguments, and either answer the task or drive the surface the
   deployment declares.

   `boot` and `serve` are the composition's entries, passed in rather than required here: this
   module does not depend on the harness repository, so a deployment that runs no command line
   carries no path to one.

   A task on the command line is a one-shot run through `boot`. A command line with no task
   asks the deployment's document what surface it declares: `serve` answers a procedure that
   drives it, or #f for a document that declares none — and a document that declares none and
   was given no task has nothing to do, which is reported rather than exiting zero."
  (let* ((parsed (cli-arguments argv))
         (path (cdr (assq 'instance parsed)))
         (text (cdr (assq 'task parsed))))
    ;; Before any port is opened: the encoding a port gets is the locale's at that moment.
    (cli-set-locale!)
    (cond
     (text
      (cli-run text #:engine (and boot (boot path))))
     (serve
      (let ((driver (serve path)))
        (if driver
            (begin (driver) 0)
            (begin
              (display "cli: no task given, and the deployment declares no protocol surface\n"
                       (current-error-port))
              (force-output (current-error-port))
              1))))
     (else
      (display "cli: no task given\n" (current-error-port))
      (force-output (current-error-port))
      1))))
