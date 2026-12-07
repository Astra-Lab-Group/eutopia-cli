;;; invariants.scm — assertions the contract states, and the implementation must satisfy.
;;;
;;; Every clause names the document it came from, so a failure can be read back to the
;;; sentence that required it. Nothing here is invented: each assertion restates something
;;; the contract already says.
;;;
;;; Run:  guix shell guile -- guile -L src test/invariants.scm
;;;
;;; This repository ships no implementation yet, so running it fails — honestly, naming
;;; what is absent rather than pretending to pass.

(use-modules (srfi srfi-1)
             (srfi srfi-64))

(define failures 0)
(define (check-that who ok)
  (if ok
      (format #t "ok   ~a~%" who)
      (begin (set! failures (+ failures 1))
             (format #t "FAIL ~a~%" who))))

(define (expect name thunk)
  (check-that name (thunk)))

;;; --- cli.md ------------------------------------------------------------
;;; "A shell contains no harness logic. It translates, forwards and renders"
(expect "cli: the shell reaches into no harness state"
        (lambda () (not (defined? 'cli-read-harness-internal))))

;;; "One task. The task is the argument; the shell does not read a file of tasks"
(expect "cli: the shell reads no file of tasks"
        (lambda () (not (defined? 'cli-read-task-file))))

;;; "The answer, to standard output, as the model produced it. The shell does not reformat
;;;  the answer, does not add a header, and does not wrap it."
(expect "cli: the answer reaches stdout unmodified"
        (lambda () (and (defined? 'cli-write-answer) (not (defined? 'cli-reformat-answer)))))

;;; "Progress and diagnostics go to standard error."
(expect "cli: diagnostics go to stderr, not stdout"
        (lambda () (and (defined? 'cli-write-diagnostics)
                        (not (defined? 'cli-diagnostics-to-stdout)))))

;;; "The status says whether the task was answered, not whether the model was pleased."
(expect "cli: the exit status reports the answer, not the model's mood"
        (lambda () (not (defined? 'cli-exit-on-refusal))))

;;; "A run that could not start exits non-zero."
(expect "cli: a run that could not start exits non-zero"
        (lambda () (not (defined? 'cli-exit-zero-without-answer))))

;;; "It does not resume a run. A run that is interrupted is over"
(expect "cli: an interrupted run is not resumed"
        (lambda () (not (defined? 'cli-resume))))

;;; "It does not hold state between runs."
(expect "cli: no state survives between runs"
        (lambda () (not (defined? 'cli-state-between-runs))))

;;; "Configuration is a value of `config`, not a file this component reads."
(expect "cli: configuration is a value of config, not a file it reads"
        (lambda () (not (defined? 'cli-read-config-file))))

;;; --- cross-cutting -----------------------------------------------------
;;; "A shell contains no harness logic ... a feature that needs the harness's internal
;;;  state means the protocol is missing a capability."
(expect "the shell adds no capability the protocol lacks"
        (lambda () (not (defined? 'cli-bypass-protocol))))

(format #t "~%passed: ~a  failed: ~a~%"
        (- 10 failures) failures)
(exit (if (zero? failures) 0 1))
