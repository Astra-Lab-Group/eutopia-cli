;;; eutopia-cli — one task, one run, one output.
;;;
;;; Written from docs/reference/cli.md.
;;;
;;; The answer goes to standard output as the model produced it; progress and
;;; diagnostics go to standard error; the exit status says whether the task was
;;; answered, not whether the model was pleased.

(define-module (eutopia cli)
  #:use-module (eutopia cordis)
  #:use-module (ice-9 format)
  #:export (
            component-provides component-version
            cli-effect-body cli-service service-ref
            cli-run cli-progress
            ;; keyword forms
            answer-port progress-port engine))

(define-syntax answer-port
  (syntax-rules () ((_ v) (list 'answer-port v))))
(define-syntax progress-port
  (syntax-rules () ((_ v) (list 'progress-port v))))
(define-syntax engine
  (syntax-rules () ((_ v) (list 'engine v))))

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
  (parameterize ((current-progress progress-port))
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
;; The component
;; ---------------------------------------------------------------------------

(define (component-provides) '(eutopia-cli))
(define (component-version) "0.1.0")

(define (service-ref service key)
  "The operation KEY of SERVICE; one it does not carry is an error at the call site."
  (let ((p (assq key (cdr service))))
    (if p (cdr p) (error "eutopia-cli: the service has no" key))))

(define (cli-service)
  "What a consumer of this component may call."
  (list 'service
        (cons 'run cli-run)
        (cons 'progress cli-progress)))

(define (cli-effect-body ctx config)
  "The component's effect body. The kernel calls it as `(body instance-ctx config)`."
  (ctx-provide ctx 'eutopia-cli (cli-service)))

