;; Studio Registry Contract
;; Central registry for all tokenized game studios
;; Manages studio registration, validation, and metadata

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-studio-exists (err u101))
(define-constant err-studio-not-found (err u102))
(define-constant err-invalid-valuation (err u103))
(define-constant err-unauthorized (err u104))

;; Data Variables
(define-data-var next-studio-id uint u1)
(define-data-var total-studios uint u0)

;; Data Maps
;; Studio registry mapping
(define-map studios
  { studio-id: uint }
  {
    name: (string-ascii 50),
    founder: principal,
    valuation: uint,
    token-contract: (optional principal),
    status: (string-ascii 20),
    registration-date: uint,
    verified: bool,
    metadata-uri: (optional (string-ascii 200))
  }
)

;; Studio name to ID mapping for uniqueness
(define-map studio-names
  { name: (string-ascii 50) }
  { studio-id: uint }
)

;; Founder to studios mapping
(define-map founder-studios
  { founder: principal }
  { studio-ids: (list 10 uint) }
)

;; Authorization mapping for studio management
(define-map studio-admins
  { studio-id: uint, admin: principal }
  { authorized: bool }
)

;; Read-only functions
(define-read-only (get-studio-info (studio-id uint))
  (map-get? studios { studio-id: studio-id })
)

(define-read-only (get-studio-by-name (name (string-ascii 50)))
  (match (map-get? studio-names { name: name })
    studio-entry (get-studio-info (get studio-id studio-entry))
    none
  )
)

(define-read-only (get-total-studios)
  (var-get total-studios)
)

(define-read-only (get-next-studio-id)
  (var-get next-studio-id)
)

(define-read-only (is-studio-admin (studio-id uint) (admin principal))
  (default-to false 
    (get authorized (map-get? studio-admins { studio-id: studio-id, admin: admin }))
  )
)

(define-read-only (get-founder-studios (founder principal))
  (default-to (list)
    (get studio-ids (map-get? founder-studios { founder: founder }))
  )
)

;; Public functions
(define-public (register-studio 
  (name (string-ascii 50))
  (valuation uint)
  (metadata-uri (optional (string-ascii 200)))
)
  (let
    (
      (studio-id (var-get next-studio-id))
      (founder tx-sender)
    )
    ;; Validation
    (asserts! (> valuation u0) err-invalid-valuation)
    (asserts! (is-none (map-get? studio-names { name: name })) err-studio-exists)
    
    ;; Create studio record
    (map-set studios
      { studio-id: studio-id }
      {
        name: name,
        founder: founder,
        valuation: valuation,
        token-contract: none,
        status: "registered",
        registration-date: stacks-block-height,
        verified: false,
        metadata-uri: metadata-uri
      }
    )
    
    ;; Update name mapping
    (map-set studio-names { name: name } { studio-id: studio-id })
    
    ;; Update founder mapping
    (let
      (
        (current-studios (get-founder-studios founder))
      )
      (map-set founder-studios
        { founder: founder }
        { studio-ids: (unwrap-panic (as-max-len? (append current-studios studio-id) u10)) }
      )
    )
    
    ;; Set founder as admin
    (map-set studio-admins
      { studio-id: studio-id, admin: founder }
      { authorized: true }
    )
    
    ;; Update counters
    (var-set next-studio-id (+ studio-id u1))
    (var-set total-studios (+ (var-get total-studios) u1))
    
    (ok studio-id)
  )
)

(define-public (verify-studio (studio-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? studios { studio-id: studio-id })
      studio-data
        (begin
          (map-set studios
            { studio-id: studio-id }
            (merge studio-data { verified: true, status: "verified" })
          )
          (ok true)
        )
      err-studio-not-found
    )
  )
)

(define-public (set-token-contract (studio-id uint) (token-contract principal))
  (begin
    (asserts! (or 
      (is-eq tx-sender contract-owner)
      (is-studio-admin studio-id tx-sender)
    ) err-unauthorized)
    
    (match (map-get? studios { studio-id: studio-id })
      studio-data
        (begin
          (map-set studios
            { studio-id: studio-id }
            (merge studio-data { token-contract: (some token-contract) })
          )
          (ok true)
        )
      err-studio-not-found
    )
  )
)

(define-public (update-studio-status (studio-id uint) (new-status (string-ascii 20)))
  (begin
    (asserts! (or 
      (is-eq tx-sender contract-owner)
      (is-studio-admin studio-id tx-sender)
    ) err-unauthorized)
    
    (match (map-get? studios { studio-id: studio-id })
      studio-data
        (begin
          (map-set studios
            { studio-id: studio-id }
            (merge studio-data { status: new-status })
          )
          (ok true)
        )
      err-studio-not-found
    )
  )
)

(define-public (add-studio-admin (studio-id uint) (new-admin principal))
  (begin
    (asserts! (or 
      (is-eq tx-sender contract-owner)
      (is-studio-admin studio-id tx-sender)
    ) err-unauthorized)
    
    (map-set studio-admins
      { studio-id: studio-id, admin: new-admin }
      { authorized: true }
    )
    (ok true)
  )
)

(define-public (remove-studio-admin (studio-id uint) (admin principal))
  (begin
    (asserts! (or 
      (is-eq tx-sender contract-owner)
      (is-studio-admin studio-id tx-sender)
    ) err-unauthorized)
    
    ;; Prevent removing the founder
    (match (get-studio-info studio-id)
      studio-data
        (begin
          (asserts! (not (is-eq admin (get founder studio-data))) err-unauthorized)
          (map-delete studio-admins { studio-id: studio-id, admin: admin })
          (ok true)
        )
      err-studio-not-found
    )
  )
)