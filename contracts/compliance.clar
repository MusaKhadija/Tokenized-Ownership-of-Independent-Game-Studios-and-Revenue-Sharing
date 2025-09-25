;; Compliance Contract
;;
;; Regulatory compliance framework for the tokenized ownership platform.
;; This contract manages KYC/AML verification, transfer restrictions,
;; jurisdiction controls, and regulatory reporting requirements.
;;
;; Features:
;; - KYC/AML verification system
;; - Transfer eligibility checking
;; - Jurisdiction-based restrictions
;; - Regulatory reporting and audit trails
;; - Compliance rule management

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u2001))
(define-constant ERR-INVESTOR-NOT-FOUND (err u2002))
(define-constant ERR-INVESTOR-NOT-VERIFIED (err u2003))
(define-constant ERR-TRANSFER-RESTRICTED (err u2004))
(define-constant ERR-JURISDICTION-BLOCKED (err u2005))
(define-constant ERR-INVALID-VERIFICATION-LEVEL (err u2006))
(define-constant ERR-COMPLIANCE-RULE-NOT-FOUND (err u2007))
(define-constant ERR-INVALID-RULE-TYPE (err u2008))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-JURISDICTION-LENGTH u10)
(define-constant MAX-RULE-NAME-LENGTH u50)

;; Verification levels
(define-constant VERIFICATION-NONE u0)
(define-constant VERIFICATION-BASIC u1)
(define-constant VERIFICATION-ENHANCED u2)
(define-constant VERIFICATION-INSTITUTIONAL u3)

;; Rule types
(define-constant RULE-TYPE-TRANSFER "transfer")
(define-constant RULE-TYPE-JURISDICTION "jurisdiction")
(define-constant RULE-TYPE-VERIFICATION "verification")
(define-constant RULE-TYPE-AMOUNT "amount")

;; Data variables
(define-data-var compliance-officer principal CONTRACT-OWNER)
(define-data-var global-compliance-enabled bool true)
(define-data-var min-verification-level uint VERIFICATION-BASIC)
(define-data-var max-transfer-amount uint u1000000000) ;; 1 billion micro-STX

;; Investor verification data
(define-map verified-investors
  { investor: principal }
  {
    verification-level: uint,
    jurisdiction: (string-ascii 10),
    verification-date: uint,
    expiry-date: uint,
    verified-by: principal,
    accredited: bool,
    institutional: bool
  }
)

;; Blocked jurisdictions
(define-map blocked-jurisdictions
  { jurisdiction: (string-ascii 10) }
  { blocked: bool, reason: (string-ascii 100) }
)

;; Transfer restrictions
(define-map transfer-restrictions
  { from: principal, to: principal }
  { restricted: bool, reason: (string-ascii 100) }
)

;; Compliance rules
(define-map compliance-rules
  { rule-id: uint }
  {
    name: (string-ascii 50),
    rule-type: (string-ascii 20),
    active: bool,
    parameters: (string-ascii 200),
    created-by: principal,
    created-at: uint
  }
)

;; Rule counter
(define-data-var rule-counter uint u0)

;; Compliance officers
(define-map compliance-officers
  { officer: principal }
  { authorized: bool }
)

;; Initialize contract owner as compliance officer
(map-set compliance-officers { officer: CONTRACT-OWNER } { authorized: true })

;; Read-only functions

;; Get investor verification status
;; @param investor: principal to check
;; @returns: verification data or none if not found
(define-read-only (get-investor-verification (investor principal))
  (map-get? verified-investors { investor: investor })
)

;; Check if investor is verified
;; @param investor: principal to check
;; @returns: true if verified, false otherwise
(define-read-only (is-investor-verified (investor principal))
  (match (map-get? verified-investors { investor: investor })
    verification-data (and
      (>= (get verification-level verification-data) (var-get min-verification-level))
      (> (get expiry-date verification-data) block-height)
    )
    false
  )
)

;; Check if jurisdiction is blocked
;; @param jurisdiction: jurisdiction code to check
;; @returns: true if blocked, false otherwise
(define-read-only (is-jurisdiction-blocked (jurisdiction (string-ascii 10)))
  (default-to false (get blocked (map-get? blocked-jurisdictions { jurisdiction: jurisdiction })))
)

;; Check transfer eligibility
;; @param from: sender principal
;; @param to: recipient principal
;; @param amount: transfer amount
;; @returns: true if transfer is allowed, false otherwise
(define-read-only (is-transfer-eligible (from principal) (to principal) (amount uint))
  (let
    (
      (from-verification (map-get? verified-investors { investor: from }))
      (to-verification (map-get? verified-investors { investor: to }))
      (restriction (map-get? transfer-restrictions { from: from, to: to }))
    )
    (and
      ;; Global compliance must be enabled
      (var-get global-compliance-enabled)
      ;; Both parties must be verified
      (is-investor-verified from)
      (is-investor-verified to)
      ;; No specific transfer restriction
      (not (default-to false (get restricted restriction)))
      ;; Amount within limits
      (<= amount (var-get max-transfer-amount))
      ;; Jurisdictions not blocked
      (match from-verification
        from-data (not (is-jurisdiction-blocked (get jurisdiction from-data)))
        false
      )
      (match to-verification
        to-data (not (is-jurisdiction-blocked (get jurisdiction to-data)))
        false
      )
    )
  )
)

;; Check if principal is compliance officer
;; @param officer: principal to check
;; @returns: true if authorized, false otherwise
(define-read-only (is-compliance-officer (officer principal))
  (default-to false (get authorized (map-get? compliance-officers { officer: officer })))
)

;; Get compliance rule
;; @param rule-id: rule identifier
;; @returns: rule data or none if not found
(define-read-only (get-compliance-rule (rule-id uint))
  (map-get? compliance-rules { rule-id: rule-id })
)

;; Get current rule counter
;; @returns: current rule counter value
(define-read-only (get-rule-count)
  (var-get rule-counter)
)

;; Private functions

;; Validate verification level
;; @param level: verification level to validate
;; @returns: true if valid, false otherwise
(define-private (is-valid-verification-level (level uint))
  (and (>= level VERIFICATION-NONE) (<= level VERIFICATION-INSTITUTIONAL))
)

;; Validate rule type
;; @param rule-type: rule type to validate
;; @returns: true if valid, false otherwise
(define-private (is-valid-rule-type (rule-type (string-ascii 20)))
  (or
    (is-eq rule-type RULE-TYPE-TRANSFER)
    (or
      (is-eq rule-type RULE-TYPE-JURISDICTION)
      (or
        (is-eq rule-type RULE-TYPE-VERIFICATION)
        (is-eq rule-type RULE-TYPE-AMOUNT)
      )
    )
  )
)

;; Public functions

;; Verify investor (compliance officer only)
;; @param investor: principal to verify
;; @param verification-level: level of verification
;; @param jurisdiction: investor's jurisdiction
;; @param expiry-blocks: number of blocks until verification expires
;; @param accredited: whether investor is accredited
;; @param institutional: whether investor is institutional
;; @returns: (response bool uint) - success or error
(define-public (verify-investor 
  (investor principal) 
  (verification-level uint) 
  (jurisdiction (string-ascii 10))
  (expiry-blocks uint)
  (accredited bool)
  (institutional bool))
  (begin
    ;; Check authorization
    (asserts! (is-compliance-officer tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-verification-level verification-level) ERR-INVALID-VERIFICATION-LEVEL)
    (asserts! (not (is-jurisdiction-blocked jurisdiction)) ERR-JURISDICTION-BLOCKED)
    
    ;; Set verification data
    (map-set verified-investors
      { investor: investor }
      {
        verification-level: verification-level,
        jurisdiction: jurisdiction,
        verification-date: block-height,
        expiry-date: (+ block-height expiry-blocks),
        verified-by: tx-sender,
        accredited: accredited,
        institutional: institutional
      }
    )
    
    (ok true)
  )
)

;; Revoke investor verification (compliance officer only)
;; @param investor: principal to revoke verification
;; @returns: (response bool uint) - success or error
(define-public (revoke-investor-verification (investor principal))
  (begin
    ;; Check authorization
    (asserts! (is-compliance-officer tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? verified-investors { investor: investor })) ERR-INVESTOR-NOT-FOUND)
    
    ;; Remove verification
    (map-delete verified-investors { investor: investor })
    
    (ok true)
  )
)

;; Block jurisdiction (compliance officer only)
;; @param jurisdiction: jurisdiction to block
;; @param reason: reason for blocking
;; @returns: (response bool uint) - success or error
(define-public (block-jurisdiction (jurisdiction (string-ascii 10)) (reason (string-ascii 100)))
  (begin
    ;; Check authorization
    (asserts! (is-compliance-officer tx-sender) ERR-NOT-AUTHORIZED)
    
    ;; Block jurisdiction
    (map-set blocked-jurisdictions
      { jurisdiction: jurisdiction }
      { blocked: true, reason: reason }
    )
    
    (ok true)
  )
)

;; Unblock jurisdiction (compliance officer only)
;; @param jurisdiction: jurisdiction to unblock
;; @returns: (response bool uint) - success or error
(define-public (unblock-jurisdiction (jurisdiction (string-ascii 10)))
  (begin
    ;; Check authorization
    (asserts! (is-compliance-officer tx-sender) ERR-NOT-AUTHORIZED)
    
    ;; Unblock jurisdiction
    (map-set blocked-jurisdictions
      { jurisdiction: jurisdiction }
      { blocked: false, reason: "" }
    )
    
    (ok true)
  )
)

;; Add transfer restriction (compliance officer only)
;; @param from: sender principal
;; @param to: recipient principal
;; @param reason: reason for restriction
;; @returns: (response bool uint) - success or error
(define-public (add-transfer-restriction (from principal) (to principal) (reason (string-ascii 100)))
  (begin
    ;; Check authorization
    (asserts! (is-compliance-officer tx-sender) ERR-NOT-AUTHORIZED)
    
    ;; Add restriction
    (map-set transfer-restrictions
      { from: from, to: to }
      { restricted: true, reason: reason }
    )
    
    (ok true)
  )
)

;; Remove transfer restriction (compliance officer only)
;; @param from: sender principal
;; @param to: recipient principal
;; @returns: (response bool uint) - success or error
(define-public (remove-transfer-restriction (from principal) (to principal))
  (begin
    ;; Check authorization
    (asserts! (is-compliance-officer tx-sender) ERR-NOT-AUTHORIZED)
    
    ;; Remove restriction
    (map-delete transfer-restrictions { from: from, to: to })
    
    (ok true)
  )
)

;; Add compliance officer (contract owner only)
;; @param new-officer: principal to grant compliance officer privileges
;; @returns: (response bool uint) - success or error
(define-public (add-compliance-officer (new-officer principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set compliance-officers { officer: new-officer } { authorized: true })
    (ok true)
  )
)

;; Remove compliance officer (contract owner only)
;; @param officer-to-remove: principal to revoke compliance officer privileges
;; @returns: (response bool uint) - success or error
(define-public (remove-compliance-officer (officer-to-remove principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq officer-to-remove CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    (map-set compliance-officers { officer: officer-to-remove } { authorized: false })
    (ok true)
  )
)

;; Set minimum verification level (compliance officer only)
;; @param new-level: new minimum verification level
;; @returns: (response bool uint) - success or error
(define-public (set-min-verification-level (new-level uint))
  (begin
    (asserts! (is-compliance-officer tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-verification-level new-level) ERR-INVALID-VERIFICATION-LEVEL)
    (var-set min-verification-level new-level)
    (ok true)
  )
)

;; Set maximum transfer amount (compliance officer only)
;; @param new-amount: new maximum transfer amount
;; @returns: (response bool uint) - success or error
(define-public (set-max-transfer-amount (new-amount uint))
  (begin
    (asserts! (is-compliance-officer tx-sender) ERR-NOT-AUTHORIZED)
    (var-set max-transfer-amount new-amount)
    (ok true)
  )
)

;; Enable/disable global compliance (contract owner only)
;; @param enabled: whether to enable global compliance
;; @returns: (response bool uint) - success or error
(define-public (set-global-compliance (enabled bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set global-compliance-enabled enabled)
    (ok true)
  )
)
