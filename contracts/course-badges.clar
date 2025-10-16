
;; title: course-badges
;; version: 1.0.0
;; summary: Smart contract for managing online course completion badges and certifications
;; description: This contract enables course providers to issue digital badges for course completion,
;;              tracks student progress, and maintains a verifiable record of achievements.

;; traits
;;

;; token definitions
;;

;; constants
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_COURSE_NOT_FOUND (err u101))
(define-constant ERR_BADGE_ALREADY_ISSUED (err u102))
(define-constant ERR_COURSE_ALREADY_EXISTS (err u103))
(define-constant ERR_INVALID_COURSE_DATA (err u104))
(define-constant ERR_STUDENT_NOT_ENROLLED (err u105))
(define-constant ERR_COURSE_NOT_ACTIVE (err u106))
(define-constant ERR_INVALID_BADGE_ID (err u107))

(define-constant CONTRACT_OWNER tx-sender)

;; data vars
(define-data-var next-course-id uint u1)
(define-data-var next-badge-id uint u1)
(define-data-var platform-fee uint u0)

;; data maps
;; Course information storage
(define-map courses
  { course-id: uint }
  {
    title: (string-utf8 100),
    instructor: principal,
    description: (string-utf8 500),
    duration-hours: uint,
    is-active: bool,
    created-at: uint,
    completion-requirement: uint ;; percentage required to complete (0-100)
  }
)

;; Student enrollment tracking
(define-map enrollments
  { student: principal, course-id: uint }
  {
    enrolled-at: uint,
    progress: uint, ;; progress percentage (0-100)
    completed: bool,
    completion-date: (optional uint)
  }
)

;; Badge records
(define-map badges
  { badge-id: uint }
  {
    student: principal,
    course-id: uint,
    issued-at: uint,
    instructor: principal,
    final-score: uint, ;; final score percentage (0-100)
    certificate-hash: (string-utf8 64) ;; IPFS hash or similar
  }
)

;; Student badge counts
(define-map student-badge-counts
  { student: principal }
  { count: uint }
)

;; Course statistics
(define-map course-stats
  { course-id: uint }
  {
    total-enrollments: uint,
    total-completions: uint,
    average-score: uint
  }
)

;; public functions
;; Create a new course
(define-public (create-course (title (string-utf8 100)) 
                             (description (string-utf8 500))
                             (duration-hours uint)
                             (completion-requirement uint))
  (let ((course-id (var-get next-course-id)))
    (asserts! (and (> (len title) u0) (<= (len title) u100)) ERR_INVALID_COURSE_DATA)
    (asserts! (<= (len description) u500) ERR_INVALID_COURSE_DATA)
    (asserts! (and (>= completion-requirement u0) (<= completion-requirement u100)) ERR_INVALID_COURSE_DATA)
    
    (map-set courses
      { course-id: course-id }
      {
        title: title,
        instructor: tx-sender,
        description: description,
        duration-hours: duration-hours,
        is-active: true,
        created-at: stacks-block-height,
        completion-requirement: completion-requirement
      }
    )
    
    ;; Initialize course stats
    (map-set course-stats
      { course-id: course-id }
      {
        total-enrollments: u0,
        total-completions: u0,
        average-score: u0
      }
    )
    
    (var-set next-course-id (+ course-id u1))
    (ok course-id)
  )
)

;; Enroll a student in a course
(define-public (enroll-student (course-id uint))
  (let ((course (unwrap! (map-get? courses { course-id: course-id }) ERR_COURSE_NOT_FOUND))
        (existing-enrollment (map-get? enrollments { student: tx-sender, course-id: course-id })))
    
    (asserts! (get is-active course) ERR_COURSE_NOT_ACTIVE)
    (asserts! (is-none existing-enrollment) ERR_BADGE_ALREADY_ISSUED)
    
    ;; Create enrollment record
    (map-set enrollments
      { student: tx-sender, course-id: course-id }
      {
        enrolled-at: stacks-block-height,
        progress: u0,
        completed: false,
        completion-date: none
      }
    )
    
    ;; Update course stats
    (let ((stats (unwrap! (map-get? course-stats { course-id: course-id }) ERR_COURSE_NOT_FOUND)))
      (map-set course-stats
        { course-id: course-id }
        (merge stats { total-enrollments: (+ (get total-enrollments stats) u1) })
      )
    )
    
    (ok true)
  )
)

;; Update student progress (only course instructor)
(define-public (update-progress (student principal) (course-id uint) (progress uint))
  (let ((course (unwrap! (map-get? courses { course-id: course-id }) ERR_COURSE_NOT_FOUND))
        (enrollment (unwrap! (map-get? enrollments { student: student, course-id: course-id }) ERR_STUDENT_NOT_ENROLLED)))
    
    (asserts! (is-eq tx-sender (get instructor course)) ERR_UNAUTHORIZED)
    (asserts! (<= progress u100) ERR_INVALID_COURSE_DATA)
    
    (map-set enrollments
      { student: student, course-id: course-id }
      (merge enrollment { progress: progress })
    )
    
    (ok true)
  )
)

;; Issue completion badge
(define-public (issue-badge (student principal) 
                           (course-id uint) 
                           (final-score uint)
                           (certificate-hash (string-utf8 64)))
  (let ((course (unwrap! (map-get? courses { course-id: course-id }) ERR_COURSE_NOT_FOUND))
        (enrollment (unwrap! (map-get? enrollments { student: student, course-id: course-id }) ERR_STUDENT_NOT_ENROLLED))
        (badge-id (var-get next-badge-id)))
    
    (asserts! (is-eq tx-sender (get instructor course)) ERR_UNAUTHORIZED)
    (asserts! (not (get completed enrollment)) ERR_BADGE_ALREADY_ISSUED)
    (asserts! (>= final-score (get completion-requirement course)) ERR_INVALID_COURSE_DATA)
    (asserts! (<= final-score u100) ERR_INVALID_COURSE_DATA)
    
    ;; Create badge record
    (map-set badges
      { badge-id: badge-id }
      {
        student: student,
        course-id: course-id,
        issued-at: stacks-block-height,
        instructor: (get instructor course),
        final-score: final-score,
        certificate-hash: certificate-hash
      }
    )
    
    ;; Update enrollment as completed
    (map-set enrollments
      { student: student, course-id: course-id }
      (merge enrollment { 
        completed: true, 
        completion-date: (some stacks-block-height),
        progress: u100 
      })
    )
    
    ;; Update student badge count
    (let ((current-count (default-to { count: u0 } 
                                   (map-get? student-badge-counts { student: student }))))
      (map-set student-badge-counts
        { student: student }
        { count: (+ (get count current-count) u1) }
      )
    )
    
    ;; Update course statistics
    (let ((stats (unwrap! (map-get? course-stats { course-id: course-id }) ERR_COURSE_NOT_FOUND))
          (new-completions (+ (get total-completions stats) u1))
          (current-avg (get average-score stats))
          (new-avg (if (is-eq new-completions u1) 
                      final-score 
                      (/ (+ (* current-avg (- new-completions u1)) final-score) new-completions))))
      (map-set course-stats
        { course-id: course-id }
        (merge stats { 
          total-completions: new-completions,
          average-score: new-avg 
        })
      )
    )
    
    (var-set next-badge-id (+ badge-id u1))
    (ok badge-id)
  )
)

;; Toggle course active status (instructor only)
(define-public (toggle-course-status (course-id uint))
  (let ((course (unwrap! (map-get? courses { course-id: course-id }) ERR_COURSE_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get instructor course)) ERR_UNAUTHORIZED)
    
    (map-set courses
      { course-id: course-id }
      (merge course { is-active: (not (get is-active course)) })
    )
    
    (ok (not (get is-active course)))
  )
)

;; read only functions
;; Get course information
(define-read-only (get-course (course-id uint))
  (map-get? courses { course-id: course-id })
)

;; Get enrollment information
(define-read-only (get-enrollment (student principal) (course-id uint))
  (map-get? enrollments { student: student, course-id: course-id })
)

;; Get badge information
(define-read-only (get-badge (badge-id uint))
  (map-get? badges { badge-id: badge-id })
)

;; Get student's total badge count
(define-read-only (get-student-badge-count (student principal))
  (default-to u0 (get count (map-get? student-badge-counts { student: student })))
)

;; Get course statistics
(define-read-only (get-course-stats (course-id uint))
  (map-get? course-stats { course-id: course-id })
)

;; Check if student has completed course
(define-read-only (has-completed-course (student principal) (course-id uint))
  (match (map-get? enrollments { student: student, course-id: course-id })
    enrollment (get completed enrollment)
    false
  )
)

;; Verify badge authenticity
(define-read-only (verify-badge (badge-id uint) (expected-student principal))
  (match (map-get? badges { badge-id: badge-id })
    badge (is-eq (get student badge) expected-student)
    false
  )
)

;; Get next available course ID
(define-read-only (get-next-course-id)
  (var-get next-course-id)
)

;; Get next available badge ID
(define-read-only (get-next-badge-id)
  (var-get next-badge-id)
)

;; private functions
;; No private functions needed for this implementation
