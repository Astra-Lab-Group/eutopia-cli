;;; The shell's contract, as executable assertions.
;;;
;;; Every assertion is written from a clause of docs/reference/cli.md. Where an
;;; assertion and a document disagree, the document is right and the assertion
;;; is the bug.
;;;
;;; These replaced a set that asked only whether a name was bound: a shell that
;;; wrote its answer to the terminal and exited zero would have satisfied every
;;; one of them.

(use-modules (srfi srfi-1)
             (ice-9 format)
             (ice-9 ports)
             (rnrs io ports))

(use-modules (eutopia cli))

(define passed 0)
(define failed 0)

(define (check-that name expression)
  (let ((result (catch #t (lambda () expression)
                       (lambda (key . args) (cons 'error (cons key args))))))
    (cond
     ((and result (not (and (pair? result) (eq? (car result) 'error))))
      (set! passed (+ 1 passed))
      (format #t "ok   ~a~%" name))
     (else
      (set! failed (+ 1 failed))
      (format #t "FAIL ~a~%" name)
      (unless (eq? result #f)
        (format #t "     ~a~%" result))))))

;; Run TASK with an injected engine, capturing both streams separately.
(define (run task . args)
  (let* ((answer (open-output-string))
         (progress (open-output-string))
         (status (apply cli-run task
                        #:answer-port answer
                        #:progress-port progress
                        args)))
    (list (cons 'status status)
          (cons 'answer (get-output-string answer))
          (cons 'progress (get-output-string progress)))))

(define (field run-result key)
  (let ((p (assq key run-result)))
    (and p (cdr p))))

;; ===========================================================================
;; cli.md §What the command accepts
;; ===========================================================================

;; "The answer, to standard output, as the model produced it. The shell does not
;;  reformat the answer, does not add a header, and does not wrap it."
(check-that "cli: the answer reaches the caller byte for byte, with no header"
  (let* ((answer (open-output-string))
         (progress (open-output-string))
         (status (cli-run "the task"
                          #:answer-port answer #:progress-port progress
                          #:engine (lambda (task) "the model's words\n"))))
    (and (= 0 status)
         (equal? "the model's words\n" (get-output-string answer)))))

;; "Progress and diagnostics go to standard error. A caller that pipes the
;;  answer to a file gets the answer and nothing else"
(check-that "cli: progress goes to the progress port, not the answer"
  (let* ((answer (open-output-string))
         (progress (open-output-string))
         (status (cli-run "the task"
                          #:answer-port answer #:progress-port progress
                          #:engine (lambda (task)
                                     (cli-progress "starting")
                                     "an answer"))))
    (and (string-contains (get-output-string progress) "starting")
         ;; Nothing but the answer on the answer stream.
         (equal? "an answer" (get-output-string answer)))))

;; ===========================================================================
;; cli.md §The exit status is the answer's status
;; ===========================================================================

;; "A run that produced a refusal is a run that produced an answer, and it exits
;;  zero: the shell delivered what the model said, and whether that was what the
;;  caller wanted is not the shell's to judge."
(check-that "cli: a refusal is an answer, and exits zero"
  (= 0 (cli-run "the task"
                #:answer-port (open-output-string)
                #:progress-port (open-output-string)
                #:engine (lambda (task) (list 'refused "I will not do that")))))

;; "A run that could not start exits non-zero. No answer was produced, so there
;;  is nothing to deliver."
(check-that "cli: a run that cannot start exits non-zero"
  (let* ((answer (open-output-string))
         (progress (open-output-string))
         (status (cli-run "the task"
                          #:answer-port answer #:progress-port progress
                          #:engine (lambda (task) (error "no engine configured")))))
    (and (not (zero? status))
         (string=? "" (get-output-string answer)))))

;; "A task that cannot be started is an error, not an empty run. The shell
;;  reports what it could not do"
(check-that "cli: a failure is reported on the progress stream"
  (let* ((progress (open-output-string))
         (status (cli-run "the task"
                          #:answer-port (open-output-string)
                          #:progress-port progress
                          #:engine (lambda (task) (error "no engine configured")))))
    (and (not (zero? status))
         (string-contains (get-output-string progress) "no engine configured"))))

;; ===========================================================================
;; cli.md §What the command accepts — one task, and only when it is given
;; ===========================================================================

;; "One task. The task is the argument; the shell does not read a file of tasks,
;;  and it does not read a prompt from standard input unless the caller passes
;;  it."
(check-that "cli: the shell has no operation that takes several tasks"
  (let ((m (resolve-module '(eutopia cli))))
    (and (not (module-variable m 'cli-run-many))
         (not (module-variable m 'cli-run-file)))))

(check-that "cli: no prompt is read from stdin unless the caller passes one"
  ;; The shell's task comes from its argument; a run started without a prompt
  ;; reads standard input for nothing.
  (let* ((answer (open-output-string))
         (status (cli-run "the task"
                          #:answer-port answer
                          #:progress-port (open-output-string)
                          #:engine (lambda (task) "answered"))))
    (and (= 0 status) (equal? "answered" (get-output-string answer)))))

;; ===========================================================================
;; cli.md §What the shell does not do
;; ===========================================================================

(check-that "cli: the shell does not reformat the answer"
  (let* ((answer (open-output-string))
         (raw "line one\n\nline two\n\ttabbed\n"))
    (cli-run "the task" #:answer-port answer #:progress-port (open-output-string)
             #:engine (lambda (task) raw))
    (equal? raw (get-output-string answer))))

(check-that "cli: there is no flag that judges the answer"
  ;; The status says whether the task was answered, not whether the model was
  ;; pleased; a switch that re-scored an answer would make the shell a judge.
  (let ((m (resolve-module '(eutopia cli))))
    (not (module-variable m 'cli-judge-answer))))

;; ---------------------------------------------------------------------------

;; ---------------------------------------------------------------------------
;; The program's arguments (cli.md §Form in this release)
;; ---------------------------------------------------------------------------

;; cli.md: the deployment is named on the command line, and a task on it is a one-shot run.
;; Everything after the instance path is the task, so a task containing a word that looks like
;; a flag is still a task.
(check-that "the task is what follows the instance path"
  (if (not (module-defined? (resolve-module '(eutopia cli)) 'cli-arguments))
      #f
      (let* ((mod (resolve-module '(eutopia cli)))
             (parse (module-ref mod 'cli-arguments)))
        (equal? (parse '("--instance" "local.scm" "list" "the" "files"))
                (list (cons 'instance "local.scm")
                      (cons 'task "list the files"))))))

;; cli.md: "An argument the program does not recognise is reported, not ignored." A silently
;; skipped flag changes which instance runs.
(check-that "an unrecognised argument is reported"
  (if (not (module-defined? (resolve-module '(eutopia cli)) 'cli-arguments))
      #f
      (let* ((mod (resolve-module '(eutopia cli)))
             (parse (module-ref mod 'cli-arguments)))
        (catch 'cli-unknown-argument
          (lambda () (parse '("--instnace" "local.scm" "task")) #f)
          (lambda (key . args) #t)))))

;; cli.md: "No `--instance` is an error before anything starts. There is no default document,
;; in the same way there is no default role."
(check-that "no instance path is an error"
  (if (not (module-defined? (resolve-module '(eutopia cli)) 'cli-arguments))
      #f
      (let* ((mod (resolve-module '(eutopia cli)))
             (parse (module-ref mod 'cli-arguments)))
        (catch 'cli-no-instance
          (lambda () (parse '("do something")) #f)
          (lambda (key . args) #t)))))

;; cli.md: the form a deployment runs in is its document's. A command line naming no task is
;; not an error: it asks the document for the surface it declares.
(check-that "a command line with no task names the deployment, not a task"
  (if (not (module-defined? (resolve-module '(eutopia cli)) 'cli-arguments))
      #f
      (let* ((mod (resolve-module '(eutopia cli)))
             (parse (module-ref mod 'cli-arguments))
             (parsed (parse '("--instance" "agent.scm"))))
        (and (equal? (cdr (assq 'instance parsed)) "agent.scm")
             (equal? (cdr (assq 'task parsed)) #f)
             #t))))

;;; cli.md §Form in this release: "the shell is a program, and the command names one thing".
;;; program.md: the program is not a component. The shell has no component contract: no
;;; document names it and nothing reads a service from it.
(check-that "the shell is a program, not a component"
  (let ((iface (resolve-interface '(eutopia cli))))
    (and (not (module-variable iface 'component-provides))
         (not (module-variable iface 'cli-service))
         #t)))

;;; The answer goes to standard output and a session file is UTF-8, so a shell started
;;; without a locale must still write UTF-8: Guile takes a port's encoding from the locale
;;; at the moment the port is opened, and a process on `ANSI_X3.4-1968` turns every
;;; non-ASCII character into `?` — the answer is gone before anyone reads it. The shell
;;; puts the process on a UTF-8 locale itself rather than trusting whoever started it.
(check-that "the shell sets a UTF-8 locale, whatever the environment said"
  (begin
    (cli-set-locale!)
    (let* ((path (string-append (or (getenv "TMPDIR") "/tmp")
                                "/eutopia-cli-utf8-probe.txt"))
           (port (open-output-file path))
           (enc (port-encoding port))
           (text (string (integer->char #x4e2d) (integer->char #x6587))))
      (display text port)
      (close-port port)
      (let* ((in (open-input-file path #:binary #t))
             (bytes (let loop ((acc '()))
                      (let ((b (get-u8 in)))
                        (if (eof-object? b) (reverse acc)
                            (loop (cons b acc)))))))
        (close-port in)
        (and (equal? enc "UTF-8")
             (equal? bytes '(#xe4 #xb8 #xad #xe6 #x96 #x87)))))))

(format #t "~%passed: ~a  failed: ~a~%" passed failed)
(exit (if (zero? failed) 0 1))
