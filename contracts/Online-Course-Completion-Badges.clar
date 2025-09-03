;; Online Course Completion Badges Smart Contract

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-already-completed (err u104))
(define-constant err-course-not-active (err u105))
(define-constant err-invalid-instructor (err u106))
(define-constant err-not-enrolled (err u107))
(define-constant err-invalid-badge-type (err u108))
(define-constant err-invalid-rating (err u109))
(define-constant err-not-completed (err u110))
(define-constant err-already-rated (err u111))

(define-data-var next-course-id uint u1)
(define-data-var next-badge-id uint u1)

(define-map courses
    { course-id: uint }
    {
        title: (string-ascii 100),
        instructor: principal,
        description: (string-ascii 500),
        duration-blocks: uint,
        max-students: uint,
        current-students: uint,
        is-active: bool,
        created-at: uint,
        badge-type: (string-ascii 50),
    }
)

(define-map course-enrollments
    {
        course-id: uint,
        student: principal,
    }
    {
        enrolled-at: uint,
        completed: bool,
        completion-date: (optional uint),
        progress: uint,
        badge-earned: bool,
    }
)

(define-map student-badges
    { badge-id: uint }
    {
        student: principal,
        course-id: uint,
        badge-type: (string-ascii 50),
        earned-at: uint,
        instructor: principal,
        course-title: (string-ascii 100),
        verification-hash: (buff 32),
    }
)

(define-map student-badge-count
    { student: principal }
    { count: uint }
)

(define-map instructor-courses
    { instructor: principal }
    { course-ids: (list 100 uint) }
)

(define-map course-completions
    { course-id: uint }
    { completion-count: uint }
)

(define-map course-ratings
    {
        course-id: uint,
        student: principal,
    }
    {
        rating: uint,
        rated-at: uint,
    }
)

(define-map course-rating-stats
    { course-id: uint }
    {
        total-ratings: uint,
        total-score: uint,
        average-rating: uint,
    }
)

(define-public (create-course
        (title (string-ascii 100))
        (description (string-ascii 500))
        (duration-blocks uint)
        (max-students uint)
        (badge-type (string-ascii 50))
    )
    (let (
            (course-id (var-get next-course-id))
            (current-block stacks-block-height)
        )
        (asserts! (> (len title) u0) (err u400))
        (asserts! (> duration-blocks u0) (err u401))
        (asserts! (> max-students u0) (err u402))
        (asserts! (> (len badge-type) u0) err-invalid-badge-type)

        (map-set courses { course-id: course-id } {
            title: title,
            instructor: tx-sender,
            description: description,
            duration-blocks: duration-blocks,
            max-students: max-students,
            current-students: u0,
            is-active: true,
            created-at: current-block,
            badge-type: badge-type,
        })

        (let ((current-courses (default-to (list)
                (get course-ids
                    (map-get? instructor-courses { instructor: tx-sender })
                ))))
            (map-set instructor-courses { instructor: tx-sender } { course-ids: (unwrap! (as-max-len? (append current-courses course-id) u100)
                (err u403)
            ) }
            )
        )

        (map-set course-completions { course-id: course-id } { completion-count: u0 })
        (map-set course-rating-stats { course-id: course-id } {
            total-ratings: u0,
            total-score: u0,
            average-rating: u0,
        })

        (var-set next-course-id (+ course-id u1))
        (ok course-id)
    )
)

(define-public (enroll-in-course (course-id uint))
    (let (
            (course-info (unwrap! (map-get? courses { course-id: course-id }) err-not-found))
            (current-block stacks-block-height)
        )
        (asserts! (get is-active course-info) err-course-not-active)
        (asserts!
            (< (get current-students course-info) (get max-students course-info))
            (err u300)
        )
        (asserts!
            (is-none (map-get? course-enrollments {
                course-id: course-id,
                student: tx-sender,
            }))
            err-already-exists
        )

        (map-set course-enrollments {
            course-id: course-id,
            student: tx-sender,
        } {
            enrolled-at: current-block,
            completed: false,
            completion-date: none,
            progress: u0,
            badge-earned: false,
        })

        (map-set courses { course-id: course-id }
            (merge course-info { current-students: (+ (get current-students course-info) u1) })
        )

        (ok true)
    )
)

(define-public (update-progress
        (course-id uint)
        (student principal)
        (progress uint)
    )
    (let (
            (course-info (unwrap! (map-get? courses { course-id: course-id }) err-not-found))
            (enrollment (unwrap!
                (map-get? course-enrollments {
                    course-id: course-id,
                    student: student,
                })
                err-not-enrolled
            ))
        )
        (asserts! (is-eq tx-sender (get instructor course-info)) err-unauthorized)
        (asserts! (<= progress u100) (err u200))
        (asserts! (not (get completed enrollment)) err-already-completed)

        (map-set course-enrollments {
            course-id: course-id,
            student: student,
        }
            (merge enrollment { progress: progress })
        )

        (ok true)
    )
)

(define-public (complete-course
        (course-id uint)
        (student principal)
    )
    (let (
            (course-info (unwrap! (map-get? courses { course-id: course-id }) err-not-found))
            (enrollment (unwrap!
                (map-get? course-enrollments {
                    course-id: course-id,
                    student: student,
                })
                err-not-enrolled
            ))
            (current-block stacks-block-height)
            (badge-id (var-get next-badge-id))
            (verification-hash (sha256 (concat
                (concat (unwrap-panic (to-consensus-buff? course-id))
                    (unwrap-panic (to-consensus-buff? student))
                )
                (unwrap-panic (to-consensus-buff? current-block))
            )))
        )
        (asserts! (is-eq tx-sender (get instructor course-info)) err-unauthorized)
        (asserts! (not (get completed enrollment)) err-already-completed)
        (asserts! (get is-active course-info) err-course-not-active)

        (map-set course-enrollments {
            course-id: course-id,
            student: student,
        }
            (merge enrollment {
                completed: true,
                completion-date: (some current-block),
                progress: u100,
                badge-earned: true,
            })
        )

        (map-set student-badges { badge-id: badge-id } {
            student: student,
            course-id: course-id,
            badge-type: (get badge-type course-info),
            earned-at: current-block,
            instructor: (get instructor course-info),
            course-title: (get title course-info),
            verification-hash: verification-hash,
        })

        (let ((current-count (default-to u0
                (get count (map-get? student-badge-count { student: student }))
            )))
            (map-set student-badge-count { student: student } { count: (+ current-count u1) })
        )

        (let ((completion-info (unwrap! (map-get? course-completions { course-id: course-id })
                err-not-found
            )))
            (map-set course-completions { course-id: course-id } { completion-count: (+ (get completion-count completion-info) u1) })
        )

        (var-set next-badge-id (+ badge-id u1))
        (ok badge-id)
    )
)

(define-public (deactivate-course (course-id uint))
    (let ((course-info (unwrap! (map-get? courses { course-id: course-id }) err-not-found)))
        (asserts! (is-eq tx-sender (get instructor course-info)) err-unauthorized)

        (map-set courses { course-id: course-id }
            (merge course-info { is-active: false })
        )

        (ok true)
    )
)

(define-public (reactivate-course (course-id uint))
    (let ((course-info (unwrap! (map-get? courses { course-id: course-id }) err-not-found)))
        (asserts! (is-eq tx-sender (get instructor course-info)) err-unauthorized)

        (map-set courses { course-id: course-id }
            (merge course-info { is-active: true })
        )

        (ok true)
    )
)

(define-public (rate-course
        (course-id uint)
        (rating uint)
    )
    (let (
            (enrollment (unwrap!
                (map-get? course-enrollments {
                    course-id: course-id,
                    student: tx-sender,
                })
                err-not-enrolled
            ))
            (current-block stacks-block-height)
            (rating-stats (unwrap! (map-get? course-rating-stats { course-id: course-id })
                err-not-found
            ))
        )
        (asserts! (get completed enrollment) err-not-completed)
        (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
        (asserts!
            (is-none (map-get? course-ratings {
                course-id: course-id,
                student: tx-sender,
            }))
            err-already-rated
        )

        (map-set course-ratings {
            course-id: course-id,
            student: tx-sender,
        } {
            rating: rating,
            rated-at: current-block,
        })

        (let (
                (new-total-ratings (+ (get total-ratings rating-stats) u1))
                (new-total-score (+ (get total-score rating-stats) rating))
            )
            (map-set course-rating-stats { course-id: course-id } {
                total-ratings: new-total-ratings,
                total-score: new-total-score,
                average-rating: (/ (* new-total-score u100) new-total-ratings),
            })
        )

        (ok true)
    )
)

(define-read-only (get-course (course-id uint))
    (map-get? courses { course-id: course-id })
)

(define-read-only (get-enrollment
        (course-id uint)
        (student principal)
    )
    (map-get? course-enrollments {
        course-id: course-id,
        student: student,
    })
)

(define-read-only (get-badge (badge-id uint))
    (map-get? student-badges { badge-id: badge-id })
)

(define-read-only (get-student-badge-count (student principal))
    (default-to u0
        (get count (map-get? student-badge-count { student: student }))
    )
)

(define-read-only (get-instructor-courses (instructor principal))
    (default-to (list)
        (get course-ids (map-get? instructor-courses { instructor: instructor }))
    )
)

(define-read-only (get-course-completion-count (course-id uint))
    (default-to u0
        (get completion-count
            (map-get? course-completions { course-id: course-id })
        ))
)

(define-read-only (verify-badge
        (badge-id uint)
        (student principal)
        (course-id uint)
    )
    (match (map-get? student-badges { badge-id: badge-id })
        badge-info (and
            (is-eq (get student badge-info) student)
            (is-eq (get course-id badge-info) course-id)
        )
        false
    )
)

(define-read-only (get-current-course-id)
    (var-get next-course-id)
)

(define-read-only (get-current-badge-id)
    (var-get next-badge-id)
)

(define-read-only (is-course-instructor
        (course-id uint)
        (instructor principal)
    )
    (match (map-get? courses { course-id: course-id })
        course-info (is-eq (get instructor course-info) instructor)
        false
    )
)

(define-read-only (is-student-enrolled
        (course-id uint)
        (student principal)
    )
    (is-some (map-get? course-enrollments {
        course-id: course-id,
        student: student,
    }))
)

(define-read-only (has-completed-course
        (course-id uint)
        (student principal)
    )
    (match (map-get? course-enrollments {
        course-id: course-id,
        student: student,
    })
        enrollment (get completed enrollment)
        false
    )
)

(define-read-only (get-course-rating
        (course-id uint)
        (student principal)
    )
    (map-get? course-ratings {
        course-id: course-id,
        student: student,
    })
)

(define-read-only (get-course-rating-stats (course-id uint))
    (map-get? course-rating-stats { course-id: course-id })
)

(define-read-only (has-rated-course
        (course-id uint)
        (student principal)
    )
    (is-some (map-get? course-ratings {
        course-id: course-id,
        student: student,
    }))
)
