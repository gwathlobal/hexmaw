;;;; Quicklisp's downloads, made safe: over HTTPS and checked against tools/ql-lock.txt.
;;;;
;;;; Quicklisp's own client speaks only plain HTTP and checks an archive only by its size, so
;;;; anyone on the network path could hand it other code, which loading would then run. This
;;;; file replaces its fetch (`install-hook`, run as it loads once Quicklisp is there, so
;;;; boot.lisp loads it right after .ql/setup.lisp): every URL is fetched with curl over HTTPS
;;;; only, redirects included, and the file is kept only if its SHA-256 is the one the lock
;;;; gives for that URL. A file the lock doesn't name is refused. tools/setup-ql installs the
;;;; client and the pinned dists through it (`setup`, never Quicklisp's quickstart, which
;;;; fetches the client over HTTP), checks every file already in .ql/ against the lock
;;;; (`verify-installed`), and with --lock writes the lock afresh (`setup` :lock T).
;;;;
;;;; Loaded with no Quicklisp too (setup-ql's first step), so it names nothing of Quicklisp's
;;;; until it is called. Needs curl: every system the game builds on has it (Windows 10 and
;;;; later ship curl.exe).

(require :asdf)

(defpackage #:hexmaw-ql
  (:use #:cl)
  (:export #:setup #:install-hook #:verify-installed #:sha256-file))

(in-package #:hexmaw-ql)

(defvar *root* (merge-pathnames "../" (make-pathname :name NIL :type NIL :defaults *load-truename*)))

(defparameter *lock-file* (merge-pathnames "tools/ql-lock.txt" *root*))

(defparameter *client-info-url* "https://beta.quicklisp.org/client/2021-02-13/client-info.sexp"
  "The Quicklisp client setup-ql installs, pinned like the dists.")

(defvar *lock* NIL "URL key to SHA-256, as tools/ql-lock.txt has them.")
(defvar *recording* NIL "While writing the lock: every file fetched, URL key to SHA-256.")

;;; SHA-256 (FIPS 180-4), so nothing but curl is needed.

(defparameter *sha256-k*
  (make-array 64 :element-type '(unsigned-byte 32) :initial-contents
              '(#x428a2f98 #x71374491 #xb5c0fbcf #xe9b5dba5 #x3956c25b #x59f111f1 #x923f82a4 #xab1c5ed5
                #xd807aa98 #x12835b01 #x243185be #x550c7dc3 #x72be5d74 #x80deb1fe #x9bdc06a7 #xc19bf174
                #xe49b69c1 #xefbe4786 #x0fc19dc6 #x240ca1cc #x2de92c6f #x4a7484aa #x5cb0a9dc #x76f988da
                #x983e5152 #xa831c66d #xb00327c8 #xbf597fc7 #xc6e00bf3 #xd5a79147 #x06ca6351 #x14292967
                #x27b70a85 #x2e1b2138 #x4d2c6dfc #x53380d13 #x650a7354 #x766a0abb #x81c2c92e #x92722c85
                #xa2bfe8a1 #xa81a664b #xc24b8b70 #xc76c51a3 #xd192e819 #xd6990624 #xf40e3585 #x106aa070
                #x19a4c116 #x1e376c08 #x2748774c #x34b0bcb5 #x391c0cb3 #x4ed8aa4a #x5b9cca4f #x682e6ff3
                #x748f82ee #x78a5636f #x84c87814 #x8cc70208 #x90befffa #xa4506ceb #xbef9a3f7 #xc67178f2)))

(declaim (inline rotr))
(defun rotr (x n)
  (declare (type (unsigned-byte 32) x) (type (integer 1 31) n))
  (logior (ash x (- n)) (ldb (byte 32 0) (ash x (- 32 n)))))

(defun sha256-octets (data)
  "The SHA-256 of the octet vector DATA, in lower-case hex."
  (declare (type (simple-array (unsigned-byte 8) (*)) data) (optimize speed))
  (let* ((len (length data))
         (total (* 64 (ceiling (+ len 9) 64)))
         (m (make-array total :element-type '(unsigned-byte 8) :initial-element 0))
         (k *sha256-k*)
         (h (make-array 8 :element-type '(unsigned-byte 32) :initial-contents
                        '(#x6a09e667 #xbb67ae85 #x3c6ef372 #xa54ff53a #x510e527f #x9b05688c #x1f83d9ab #x5be0cd19)))
         (w (make-array 64 :element-type '(unsigned-byte 32))))
    (declare (type (simple-array (unsigned-byte 32) (64)) k w) (type (simple-array (unsigned-byte 32) (8)) h)
             (type fixnum len total))
    (replace m data)
    (setf (aref m len) #x80)
    (let ((bits (* 8 len)))
      (dotimes (i 8) (setf (aref m (- total 1 i)) (ldb (byte 8 (* 8 i)) bits))))
    (loop for off of-type fixnum from 0 below total by 64
          do (dotimes (i 16)
               (let ((o (+ off (* 4 i))))
                 (setf (aref w i) (logior (ash (aref m o) 24) (ash (aref m (+ o 1)) 16)
                                          (ash (aref m (+ o 2)) 8) (aref m (+ o 3))))))
             (loop for i from 16 below 64
                   do (let* ((w15 (aref w (- i 15))) (w2 (aref w (- i 2)))
                             (s0 (logxor (rotr w15 7) (rotr w15 18) (ash w15 -3)))
                             (s1 (logxor (rotr w2 17) (rotr w2 19) (ash w2 -10))))
                        (setf (aref w i) (ldb (byte 32 0) (+ (aref w (- i 16)) s0 (aref w (- i 7)) s1)))))
             (let ((a (aref h 0)) (b (aref h 1)) (c (aref h 2)) (d (aref h 3))
                   (e (aref h 4)) (f (aref h 5)) (g (aref h 6)) (hh (aref h 7)))
               (declare (type (unsigned-byte 32) a b c d e f g hh))
               (dotimes (i 64)
                 (let* ((sum1 (logxor (rotr e 6) (rotr e 11) (rotr e 25)))
                        (ch (logxor (logand e f) (logand (logxor e #xffffffff) g)))
                        (t1 (ldb (byte 32 0) (+ hh sum1 ch (aref k i) (aref w i))))
                        (sum0 (logxor (rotr a 2) (rotr a 13) (rotr a 22)))
                        (maj (logxor (logand a b) (logand a c) (logand b c)))
                        (t2 (ldb (byte 32 0) (+ sum0 maj))))
                   (setf hh g g f f e e (ldb (byte 32 0) (+ d t1))
                         d c c b b a a (ldb (byte 32 0) (+ t1 t2)))))
               (loop for i from 0 for v in (list a b c d e f g hh)
                     do (setf (aref h i) (ldb (byte 32 0) (+ (aref h i) (the (unsigned-byte 32) v)))))))
    (format NIL "~(~{~8,'0x~}~)" (coerce h 'list))))

(defun read-octets (file)
  (with-open-file (in file :element-type '(unsigned-byte 8))
    (let ((data (make-array (file-length in) :element-type '(unsigned-byte 8))))
      (read-sequence data in)
      data)))

(defun sha256-file (file)
  (sha256-octets (read-octets file)))

;;; The lock: a line per file, its SHA-256 and its URL without the scheme, as sha256sum
;;; writes a hash and a name.

(defun url-key (url)
  "URL without its scheme: http and https name the same file."
  (let ((at (search "://" url)))
    (if at (subseq url (+ at 3)) url)))

(defun read-lock ()
  (let ((table (make-hash-table :test 'equal)))
    (when (probe-file *lock-file*)
      (with-open-file (in *lock-file*)
        (loop for line = (read-line in NIL)
              while line
              do (let* ((line (string-trim '(#\Space #\Tab #\Return) line))
                        (space (position #\Space line)))
                   (unless (or (zerop (length line)) (char= (char line 0) #\#) (null space))
                     (setf (gethash (string-left-trim " " (subseq line space)) table)
                           (subseq line 0 space)))))))
    table))

(defun write-lock (table)
  (let ((keys (sort (loop for key being the hash-keys of table collect key) #'string<)))
    (with-open-file (out *lock-file* :direction :output :if-exists :supersede)
      (format out "# The SHA-256 of every file Quicklisp may download for this project: the client, the~@
                   # pinned dists' indexes and every library archive the game, its tools and Swank load,~@
                   # every platform's (tools/ql-https.lisp checks each download against it). Written by~@
                   # tools/setup-ql --lock from a fresh fetch over HTTPS; do not edit by hand.~%")
      (dolist (key keys) (format out "~a  ~a~%" (gethash key table) key)))
    (length keys)))

;;; Fetching

(defun program (name)
  #+win32 (concatenate 'string name ".exe")
  #-win32 name)

(defun curl (url file)
  (let ((process (sb-ext:run-program (program "curl")
                                     (list "-fsSL" "--proto" "=https" "--proto-redir" "=https"
                                           "--retry" "5" "--retry-delay" "4"
                                           "-o" (sb-ext:native-namestring file) url)
                                     :search T :output NIL :error *error-output* :input NIL)))
    (unless (zerop (sb-ext:process-exit-code process))
      (error "curl could not fetch ~a (exit code ~d)" url (sb-ext:process-exit-code process)))))

(define-condition unverified-download (error)
  ((url :initarg :url :reader download-url)
   (expected :initarg :expected :reader expected-hash)
   (actual :initarg :actual :reader actual-hash))
  (:report (lambda (c stream)
             (if (expected-hash c)
                 (format stream "~a doesn't match tools/ql-lock.txt: its SHA-256 is ~a, the lock's ~a. ~
                                 Someone may have tampered with it on the way or at its source; it was not kept."
                         (download-url c) (actual-hash c) (expected-hash c))
                 (format stream "~a isn't in tools/ql-lock.txt, so it was not kept. A new library or ~
                                 dist version needs the lock written again: tools/setup-ql --lock."
                         (download-url c))))))

(defun verified-fetch (url file &key quietly &allow-other-keys)
  "Quicklisp's fetch: URL over HTTPS into FILE, kept only if the lock has its SHA-256."
  (let* ((key (url-key url))
         (https (concatenate 'string "https://" key))
         (file (merge-pathnames file))
         (temp (make-pathname :type (format NIL "~@[~a.~]part" (pathname-type file)) :defaults file)))
    (unless quietly (format T "~&; fetching ~a~%" https))
    (ensure-directories-exist file)
    (when (probe-file temp) (delete-file temp))
    (curl https temp)
    (let ((actual (sha256-file temp))
          (expected (gethash key *lock*)))
      (cond ((and expected (string= expected actual)))
            ((and *recording* (null expected)) (setf (gethash key *recording*) actual))
            (T (delete-file temp)
               (error 'unverified-download :url https :expected expected :actual actual))))
    (when (probe-file file) (delete-file file))
    (rename-file temp file)
    (values NIL (probe-file file))))

(defun ql (package name)
  (or (find-symbol (string name) package) (error "Quicklisp has no ~a:~a" package name)))

(defun ql-call (name &rest args)
  (apply (ql "QL-DIST" name) args))

(defun install-hook ()
  "Send every Quicklisp download through `verified-fetch`."
  (setf *lock* (read-lock))
  (setf (symbol-value (ql "QL-HTTP" '*fetch-scheme-functions*))
        (list (cons "http" 'verified-fetch) (cons "https" 'verified-fetch)))
  T)

;;; Setting up .ql/

(defun untar (tar directory)
  "Unpack the plain ustar archive TAR (the Quicklisp client's) into DIRECTORY."
  (let ((data (read-octets tar)))
    (flet ((field (start length)
             (let ((end (or (position 0 data :start start :end (+ start length)) (+ start length))))
               (map 'string #'code-char (subseq data start end)))))
      (loop with at = 0
            while (and (< (+ at 512) (length data)) (plusp (aref data at)))
            do (let* ((name (concatenate 'string
                                         (let ((prefix (field (+ at 345) 155)))
                                           (if (plusp (length prefix)) (concatenate 'string prefix "/") ""))
                                         (field at 100)))
                      (size (parse-integer (string-trim '(#\Space) (field (+ at 124) 12)) :radix 8))
                      (type (code-char (aref data (+ at 156))))
                      (path (merge-pathnames name directory)))
                 (when (or (search ".." name) (and (plusp (length name)) (char= (char name 0) #\/)))
                   (error "~a holds a file outside it: ~a" tar name))
                 (cond ((char= type #\5) (ensure-directories-exist path))
                       ((member type '(#\0 #\Nul))
                        (ensure-directories-exist path)
                        (with-open-file (out path :direction :output :element-type '(unsigned-byte 8)
                                                  :if-exists :supersede)
                          (write-sequence data out :start (+ at 512) :end (+ at 512 size)))))
                 (incf at (+ 512 (* 512 (ceiling size 512)))))))))

(defun read-client-info (file)
  (with-open-file (in file)
    (let ((*read-eval* NIL)) (read in))))

(defun bootstrap (directory)
  "Install the Quicklisp client into DIRECTORY from verified downloads, as the quickstart does."
  (let ((info-file (merge-pathnames "client-info.sexp" directory)))
    (verified-fetch *client-info-url* info-file)
    (let ((info (read-client-info info-file))
          (tar (merge-pathnames "tmp/quicklisp.tar" directory)))
      (verified-fetch (getf (getf info :client-tar) :url) tar)
      (untar tar directory)
      (verified-fetch (getf (getf info :setup) :url) (merge-pathnames "setup.lisp" directory))
      (verified-fetch (getf (getf info :asdf) :url) (merge-pathnames "asdf.lisp" directory))
      ;; With dists/ there, the client's first load doesn't install the latest Quicklisp dist
      ;; on its own (maybe-initial-setup): setup installs the pinned ones.
      (ensure-directories-exist (merge-pathnames "dists/" directory)))))

(defun install-dists (dists)
  "DISTS: (name version url) each; install those not already at that version."
  (loop for (name version url) in dists
        for dist = (ql-call 'find-dist name)
        unless (and dist (equal (ql-call 'version dist) version))
          do (funcall (ql "QL-DIST" 'install-dist) url :prompt NIL :replace T)
             (let ((dist (ql-call 'find-dist name)))
               (unless (and dist (equal (ql-call 'version dist) version))
                 (error "Installing ~a gave ~a ~a, not ~a" url name (and dist (ql-call 'version dist)) version)))))

;;; Writing the lock: every release the game may load on any platform, as tools/notices walks
;;; them (every (:feature ...) branch), installed into a fresh Quicklisp with nothing locked.

(defun dep-name (dependency)
  (cond ((stringp dependency) dependency)
        ((symbolp dependency) (string-downcase dependency))
        ((and (consp dependency) (eq (car dependency) :feature)) (dep-name (third dependency)))
        ((and (consp dependency) (member (car dependency) '(:version :require))) (dep-name (second dependency)))))

(defun install-system (name)
  "Install the release that has system NAME; true if it wasn't installed before."
  (let ((system (ql-call 'find-system (string-downcase name))))
    (when (and system (not (ql-call 'installedp system)))
      (ql-call 'ensure-installed system)
      T)))

(defun find-or-install (name)
  "The ASDF system NAME, installing it and whatever its .asd needs to load first."
  (loop repeat 50
        do (handler-case
               (handler-bind ((warning #'muffle-warning))
                 (return (or (asdf:find-system name NIL)
                             (and (install-system name) (asdf:find-system name NIL)))))
             (asdf:missing-component (c)
               (let ((missing (asdf/find-component:missing-requires c)))
                 (unless (and missing (install-system (asdf:coerce-name missing)))
                   (return NIL)))))))

(defun walk-dependencies (roots)
  (let ((seen (make-hash-table :test 'equal)))
    (labels ((walk (name)
               (let ((name (string-downcase name)))
                 (unless (gethash name seen)
                   (setf (gethash name seen) T)
                   (let ((system (handler-case (find-or-install name)
                                   (error (e)
                                     (format *error-output* "~&setup-ql: ~a: ~a~%" name e)
                                     NIL))))
                     (when system
                       (dolist (d (append (asdf:system-depends-on system)
                                          (asdf:system-defsystem-depends-on system)))
                         (let ((n (dep-name d))) (when n (walk n))))))))))
      (mapc #'walk roots))
    (hash-table-count seen)))

;;; Checking what is already in .ql/

(defun verify-installed (directory)
  "Every file of DIRECTORY's Quicklisp that came from the network, against the lock: the
client, each dist's indexes and every archive downloaded. A list of what is wrong."
  (let ((problems ()) (count 0))
    (flet ((check (file url)
             (when (probe-file file)
               (incf count)
               (let ((expected (gethash (url-key url) *lock*))
                     (actual (sha256-file file)))
                 (cond ((null expected) (push (format NIL "~a: ~a isn't in the lock" (enough-namestring file directory) url) problems))
                       ((string/= expected actual) (push (format NIL "~a doesn't match the lock (~a)" (enough-namestring file directory) url) problems)))))))
      (let ((info (read-client-info (merge-pathnames "client-info.sexp" directory))))
        (check (merge-pathnames "client-info.sexp" directory) *client-info-url*)
        (check (merge-pathnames "tmp/quicklisp.tar" directory) (getf (getf info :client-tar) :url))
        (check (merge-pathnames "setup.lisp" directory) (getf (getf info :setup) :url))
        (check (merge-pathnames "asdf.lisp" directory) (getf (getf info :asdf) :url)))
      (dolist (dist (ql-call 'all-dists))
        (check (ql-call 'relative-to dist "distinfo.txt") (ql-call 'canonical-distinfo-url dist))
        (check (ql-call 'relative-to dist "systems.txt") (ql-call 'system-index-url dist))
        (check (ql-call 'relative-to dist "releases.txt") (ql-call 'release-index-url dist))
        (dolist (release (ql-call 'provided-releases dist))
          (check (ql-call 'local-archive-file release) (ql-call 'archive-url release)))))
    (format T "~&setup-ql: ~d downloaded files checked against tools/ql-lock.txt~%" count)
    (nreverse problems)))

(defparameter *lock-roots* '("hexmaw" "hexmaw-blueprints" "swank")
  "What the lock must cover: the game, the blueprint builder, and Swank (HEXMAW_SWANK_PORT).")

(defun setup (directory dists &key lock)
  "Set up the Quicklisp in DIRECTORY with DISTS, (name version url) each, every download
verified. With LOCK, DIRECTORY is a fresh one and the lock is written from it instead."
  (let ((directory (merge-pathnames directory)))
    (setf *lock* (if lock (make-hash-table :test 'equal) (read-lock))
          *recording* (and lock (make-hash-table :test 'equal)))
    (unless (probe-file (merge-pathnames "setup.lisp" directory))
      (bootstrap directory))
    (cl:load (merge-pathnames "setup.lisp" directory))
    (install-hook)
    (when lock (setf *lock* (make-hash-table :test 'equal)))
    (install-dists dists)
    (cond (lock
           (asdf:initialize-source-registry
            `(:source-registry :ignore-inherited-configuration (:directory ,*root*)))
           (format T "~&setup-ql: walked ~d systems~%" (walk-dependencies *lock-roots*))
           (format T "~&setup-ql: wrote ~d files' hashes to tools/ql-lock.txt~%" (write-lock *recording*)))
          (T
           (let ((problems (verify-installed directory)))
             (when problems
               (format *error-output* "~&setup-ql: .ql/ doesn't match tools/ql-lock.txt:~%~{  ~a~%~}~
                                       Delete .ql/ and run tools/setup-ql again to fetch it afresh.~%" problems)
               (uiop:quit 1)))
           (with-open-file (out (merge-pathnames "verified.txt" directory) :direction :output :if-exists :supersede)
             (format out "Set up by tools/setup-ql from downloads checked against tools/ql-lock.txt.~%"))))
    T))

(when (find-package "QL-HTTP") (install-hook))
