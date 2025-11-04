(define-map courses
  { publisher: principal, course-id: uint }
  { version: uint, title: (string-utf8 200), uri: (string-utf8 500), active: bool, updated-at: uint }
)

(define-constant err-not-found (err u404))
(define-constant err-conflict (err u409))

(define-public (upsert-course (course-id uint) (title (string-utf8 200)) (uri (string-utf8 500)))
  (let
    (
      (p tx-sender)
      (existing (map-get? courses { publisher: p, course-id: course-id }))
      (new-version (match existing entry (+ (get version entry) u1) u1))
      (record { version: new-version, title: title, uri: uri, active: true, updated-at: stacks-block-height })
    )
    (map-set courses { publisher: p, course-id: course-id } record)
    (ok record)
  )
)

(define-public (deactivate-course (course-id uint))
  (let
    (
      (p tx-sender)
      (existing (map-get? courses { publisher: p, course-id: course-id }))
    )
    (match existing entry
      (let
        (
          (record { 
            version: (get version entry), 
            title: (get title entry), 
            uri: (get uri entry), 
            active: false, 
            updated-at: stacks-block-height 
          })
        )
        (begin
          (map-set courses { publisher: p, course-id: course-id } record)
          (ok record)
        )
      )
      err-not-found
    )
  )
)

(define-public (transfer-course (course-id uint) (new-publisher principal))
  (let
    (
      (p tx-sender)
      (old-key { publisher: p, course-id: course-id })
      (existing (map-get? courses old-key))
    )
    (match existing entry
      (let
        (
          (new-key { publisher: new-publisher, course-id: course-id })
          (conflict (map-get? courses new-key))
        )
        (match conflict collision
          err-conflict
          (let
            (
              (record { 
                version: (get version entry), 
                title: (get title entry), 
                uri: (get uri entry), 
                active: (get active entry), 
                updated-at: stacks-block-height 
              })
            )
            (begin
              (map-insert courses new-key record)
              (map-delete courses old-key)
              (ok true)
            )
          )
        )
      )
      err-not-found
    )
  )
)

(define-read-only (get-course (pub principal) (course-id uint))
  (map-get? courses { publisher: pub, course-id: course-id })
)

(define-read-only (is-active (pub principal) (course-id uint))
  (let ((entry (map-get? courses { publisher: pub, course-id: course-id })))
    (match entry record (get active record) false)
  )
)

(define-read-only (get-version (pub principal) (course-id uint))
  (let ((entry (map-get? courses { publisher: pub, course-id: course-id })))
    (match entry record (some (get version record)) none)
  )
)

(define-read-only (get-uri (pub principal) (course-id uint))
  (let ((entry (map-get? courses { publisher: pub, course-id: course-id })))
    (match entry record (some (get uri record)) none)
  )
)
