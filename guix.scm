;; The toolchain this repository needs to build and check its documents.
;; `guix shell -D -f guix.scm` provides it; nothing here installs into a profile.

(use-modules (guix gexp)
             (guix packages)
             (guix download)
             (guix git)
             (gnu packages python)
             (gnu packages python-xyz)
             (gnu packages version-control))

(package
  (name "eutopia-clone-dev")
  (version "0.1.0")
  (source #f)
  (build-system trivial-build-system)
  (arguments
   `(#:builder
     (begin
       (mkdir #$output)
       #t)))
  (synopsis "Development environment for eutopia-cli")
  (description
   "Provides Guile, Python and MkDocs so the documents can be checked.")
  (license license:agpl3+)
  (home-page "https://github.com/Astra-Lab-Group/eutopia-cli")
  (inputs
   `(("guile" ,guile-3.0)
     ("python" ,python)
     ("python-pyyaml" ,python-pyyaml)
     ("mkdocs" ,mkdocs)
     ("mkdocs-material" ,mkdocs-material)
     ("python-pymdown-extensions" ,python-pymdown-extensions)))
  (native-inputs '()))
