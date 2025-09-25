;; Studio Registry Contract
;;
;; Central registry for managing game studios in the tokenized ownership platform.
;; This contract handles studio registration, verification, metadata management,
;; and access control for the tokenization ecosystem.
;;
;; Features:
;; - Studio registration and verification
;; - Metadata management and updates
;; - Access control and permissions
;; - Studio status tracking
;; - Founder and admin management

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u1001))
(define-constant ERR-STUDIO-NOT-FOUND (err u1002))
(define-constant ERR-STUDIO-ALREADY-EXISTS (err u1003))
(define-constant ERR-INVALID-STUDIO-NAME (err u1004))
(define-constant ERR-INVALID-VALUATION (err u1005))
(define-constant ERR-STUDIO-NOT-ACTIVE (err u1006))
(define-constant ERR-INVALID-STATUS (err u1007))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-STUDIO-NAME-LENGTH u50)
(define-constant MIN-VALUATION u1000) ;; Minimum valuation in micro-STX
(define-constant MAX-STUDIOS u10000)

;; Data variables
(define-data-var studio-counter uint u0)
(define-data-var contract-paused bool false)

;; Studio status enumeration
(define-constant STATUS-PENDING "pending")
(define-constant STATUS-ACTIVE "active")
(define-constant STATUS-SUSPENDED "suspended")
(define-constant STATUS-TERMINATED "terminated")

;; Studio data structure
(define-map studios
  { studio-id: uint }
  {
    name: (string-ascii 50),
    founder: principal,
    valuation: uint,
    status: (string-ascii 20),
    registration-date: uint,
    last-updated: uint,
    verified: bool,
    token-contract: (optional principal),
    metadata-uri: (optional (string-utf8 256))
  }
)

;; Studio name to ID mapping for uniqueness
(define-map studio-names
  { name: (string-ascii 50) }
  { studio-id: uint }
)

;; Admin permissions
(define-map admins
  { admin: principal }
  { authorized: bool }
)

;; Studio founder permissions
(define-map studio-founders
  { studio-id: uint, founder: principal }
  { authorized: bool }
)

;; Initialize contract owner as admin
(map-set admins { admin: CONTRACT-OWNER } { authorized: true })

;; Read-only functions

;; Get studio information by ID
;; @param studio-id: unique identifier for the studio
;; @returns: studio data or none if not found
(define-read-only (get-studio-info (studio-id uint))
  (map-get? studios { studio-id: studio-id })
)

;; Get studio ID by name
;; @param name: studio name to lookup
;; @returns: studio ID or none if not found
(define-read-only (get-studio-id-by-name (name (string-ascii 50)))
  (map-get? studio-names { name: name })
)

;; Get total number of registered studios
;; @returns: current studio counter value
(define-read-only (get-studio-count)
  (var-get studio-counter)
)

;; Check if a principal is an admin
;; @param admin: principal to check
;; @returns: true if admin, false otherwise
(define-read-only (is-admin (admin principal))
  (default-to false (get authorized (map-get? admins { admin: admin })))
)

;; Check if a principal is a studio founder
;; @param studio-id: studio identifier
;; @param founder: principal to check
;; @returns: true if founder, false otherwise
(define-read-only (is-studio-founder (studio-id uint) (founder principal))
  (default-to false (get authorized (map-get? studio-founders { studio-id: studio-id, founder: founder })))
)

;; Check if contract is paused
;; @returns: true if paused, false otherwise
(define-read-only (is-contract-paused)
  (var-get contract-paused)
)

;; Private functions

;; Validate studio name
;; @param name: studio name to validate
;; @returns: true if valid, false otherwise
(define-private (is-valid-studio-name (name (string-ascii 50)))
  (and
    (> (len name) u0)
    (<= (len name) MAX-STUDIO-NAME-LENGTH)
  )
)

;; Validate studio status
;; @param status: status string to validate
;; @returns: true if valid, false otherwise
(define-private (is-valid-status (status (string-ascii 20)))
  (or
    (is-eq status STATUS-PENDING)
    (or
      (is-eq status STATUS-ACTIVE)
      (or
        (is-eq status STATUS-SUSPENDED)
        (is-eq status STATUS-TERMINATED)
      )
    )
  )
)

;; Public functions

;; Register a new game studio
;; @param name: unique name for the studio
;; @param valuation: initial valuation in micro-STX
;; @returns: (response uint uint) - studio ID or error code
(define-public (register-studio (name (string-ascii 50)) (valuation uint))
  (let
    (
      (new-studio-id (+ (var-get studio-counter) u1))
      (current-block-height block-height)
    )
    ;; Validate inputs
    (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-studio-name name) ERR-INVALID-STUDIO-NAME)
    (asserts! (>= valuation MIN-VALUATION) ERR-INVALID-VALUATION)
    (asserts! (< (var-get studio-counter) MAX-STUDIOS) ERR-NOT-AUTHORIZED)
    
    ;; Check if studio name already exists
    (asserts! (is-none (map-get? studio-names { name: name })) ERR-STUDIO-ALREADY-EXISTS)
    
    ;; Create studio record
    (map-set studios
      { studio-id: new-studio-id }
      {
        name: name,
        founder: tx-sender,
        valuation: valuation,
        status: STATUS-PENDING,
        registration-date: current-block-height,
        last-updated: current-block-height,
        verified: false,
        token-contract: none,
        metadata-uri: none
      }
    )
    
    ;; Map studio name to ID
    (map-set studio-names { name: name } { studio-id: new-studio-id })
    
    ;; Set founder permissions
    (map-set studio-founders 
      { studio-id: new-studio-id, founder: tx-sender } 
      { authorized: true }
    )
    
    ;; Update counter
    (var-set studio-counter new-studio-id)
    
    ;; Return studio ID
    (ok new-studio-id)
  )
)

;; Update studio status (admin only)
;; @param studio-id: studio to update
;; @param new-status: new status value
;; @returns: (response bool uint) - success or error
(define-public (update-studio-status (studio-id uint) (new-status (string-ascii 20)))
  (let
    (
      (studio-data (unwrap! (map-get? studios { studio-id: studio-id }) ERR-STUDIO-NOT-FOUND))
    )
    ;; Check authorization
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-status new-status) ERR-INVALID-STATUS)
    
    ;; Update studio status
    (map-set studios
      { studio-id: studio-id }
      (merge studio-data {
        status: new-status,
        last-updated: block-height
      })
    )
    
    (ok true)
  )
)

;; Verify studio (admin only)
;; @param studio-id: studio to verify
;; @returns: (response bool uint) - success or error
(define-public (verify-studio (studio-id uint))
  (let
    (
      (studio-data (unwrap! (map-get? studios { studio-id: studio-id }) ERR-STUDIO-NOT-FOUND))
    )
    ;; Check authorization
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    
    ;; Update verification status
    (map-set studios
      { studio-id: studio-id }
      (merge studio-data {
        verified: true,
        status: STATUS-ACTIVE,
        last-updated: block-height
      })
    )
    
    (ok true)
  )
)

;; Set studio token contract (admin only)
;; @param studio-id: studio identifier
;; @param token-contract: contract principal for the studio's tokens
;; @returns: (response bool uint) - success or error
(define-public (set-studio-token-contract (studio-id uint) (token-contract principal))
  (let
    (
      (studio-data (unwrap! (map-get? studios { studio-id: studio-id }) ERR-STUDIO-NOT-FOUND))
    )
    ;; Check authorization
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    
    ;; Update token contract
    (map-set studios
      { studio-id: studio-id }
      (merge studio-data {
        token-contract: (some token-contract),
        last-updated: block-height
      })
    )
    
    (ok true)
  )
)

;; Add admin (contract owner only)
;; @param new-admin: principal to grant admin privileges
;; @returns: (response bool uint) - success or error
(define-public (add-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set admins { admin: new-admin } { authorized: true })
    (ok true)
  )
)

;; Remove admin (contract owner only)
;; @param admin-to-remove: principal to revoke admin privileges
;; @returns: (response bool uint) - success or error
(define-public (remove-admin (admin-to-remove principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq admin-to-remove CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    (map-set admins { admin: admin-to-remove } { authorized: false })
    (ok true)
  )
)

;; Pause contract (admin only)
;; @returns: (response bool uint) - success or error
(define-public (pause-contract)
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (var-set contract-paused true)
    (ok true)
  )
)

;; Unpause contract (admin only)
;; @returns: (response bool uint) - success or error
(define-public (unpause-contract)
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (var-set contract-paused false)
    (ok true)
  )
)
