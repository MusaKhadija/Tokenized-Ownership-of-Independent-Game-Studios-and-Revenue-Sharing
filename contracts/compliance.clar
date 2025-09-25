;; Compliance Contract
;; Regulatory compliance and investor verification system
;; Handles KYC/AML, securities regulations, and transfer restrictions

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-unauthorized (err u101))
(define-constant err-already-verified (err u102))
(define-constant err-not-verified (err u103))
(define-constant err-transfer-blocked (err u104))
(define-constant err-invalid-jurisdiction (err u105))
(define-constant err-compliance-expired (err u106))
(define-constant err-not-found (err u107))

;; Verification levels
(define-constant verification-level-none u0)
(define-constant verification-level-basic u1)
(define-constant verification-level-enhanced u2)
(define-constant verification-level-institutional u3)

;; Data variables
(define-data-var compliance-paused bool false)
(define-data-var default-verification-period uint u52560) ;; ~1 year in blocks

;; Investor verification data
(define-map investor-verification
  { investor: principal }
  {
    verification-level: uint,
    jurisdiction: (string-ascii 3), ;; ISO country code
    verification-date: uint,
    expiry-date: uint,
    verifier: principal,
    accredited-investor: bool,
    institutional-investor: bool,
    metadata-hash: (optional (buff 32))
  }
)

;; Transfer restrictions by jurisdiction
(define-map jurisdiction-restrictions
  { jurisdiction: (string-ascii 3) }
  {
    transfers-allowed: bool,
    max-investment-amount: (optional uint),
    cooling-off-period: uint,
    requires-enhanced-verification: bool
  }
)

;; Authorized compliance officers
(define-map compliance-officers
  { officer: principal }
  {
    authorized: bool,
    jurisdiction: (optional (string-ascii 3)),
    verification-levels: (list 4 uint)
  }
)

;; Transfer compliance tracking
(define-map transfer-compliance
  { transfer-id: (buff 32) }
  {
    from-investor: principal,
    to-investor: principal,
    amount: uint,
    studio-id: uint,
    compliance-checked: bool,
    approved: bool,
    approval-timestamp: uint,
    compliance-officer: (optional principal)
  }
)

;; Regulatory reporting
(define-map regulatory-reports
  { report-id: uint }
  {
    reporting-period: uint,
    total-investors: uint,
    total-volume: uint,
    jurisdictions: (list 10 (string-ascii 3)),
    submitted-date: uint,
    submitted-by: principal
  }
)

(define-data-var next-report-id uint u1)

;; Sanctions and restricted entities
(define-map restricted-entities
  { entity: principal }
  {
    restricted: bool,
    restriction-type: (string-ascii 20), ;; "sanctions", "compliance", "legal"
    restriction-date: uint,
    notes: (optional (string-ascii 200))
  }
)

;; Read-only functions
(define-read-only (get-investor-verification (investor principal))
  (map-get? investor-verification { investor: investor })
)

(define-read-only (is-investor-verified (investor principal))
  (match (get-investor-verification investor)
    verification-data
      (and 
        (> (get verification-level verification-data) verification-level-none)
        (> (get expiry-date verification-data) stacks-block-height)
      )
    false
  )
)

(define-read-only (get-verification-level (investor principal))
  (default-to verification-level-none
    (get verification-level (map-get? investor-verification { investor: investor }))
  )
)

(define-read-only (is-accredited-investor (investor principal))
  (default-to false
    (get accredited-investor (map-get? investor-verification { investor: investor }))
  )
)

(define-read-only (is-institutional-investor (investor principal))
  (default-to false
    (get institutional-investor (map-get? investor-verification { investor: investor }))
  )
)

(define-read-only (get-jurisdiction-restrictions (jurisdiction (string-ascii 3)))
  (default-to
    {
      transfers-allowed: true,
      max-investment-amount: none,
      cooling-off-period: u0,
      requires-enhanced-verification: false
    }
    (map-get? jurisdiction-restrictions { jurisdiction: jurisdiction })
  )
)

(define-read-only (is-compliance-officer (officer principal))
  (default-to false
    (get authorized (map-get? compliance-officers { officer: officer }))
  )
)

(define-read-only (is-entity-restricted (entity principal))
  (default-to false
    (get restricted (map-get? restricted-entities { entity: entity }))
  )
)

(define-read-only (can-transfer 
  (from-investor principal) 
  (to-investor principal) 
  (amount uint)
  (studio-id uint)
)
  (let
    (
      (from-verified (is-investor-verified from-investor))
      (to-verified (is-investor-verified to-investor))
      (from-restricted (is-entity-restricted from-investor))
      (to-restricted (is-entity-restricted to-investor))
      (compliance-active (not (var-get compliance-paused)))
    )
    (and
      compliance-active
      from-verified
      to-verified
      (not from-restricted)
      (not to-restricted)
    )
  )
)

;; Public functions
(define-public (verify-investor
  (investor principal)
  (verification-level uint)
  (jurisdiction (string-ascii 3))
  (accredited-investor bool)
  (institutional-investor bool)
  (metadata-hash (optional (buff 32)))
)
  (begin
    ;; Check authorization
    (asserts! (or 
      (is-eq tx-sender contract-owner)
      (is-compliance-officer tx-sender)
    ) err-unauthorized)
    
    ;; Validate verification level
    (asserts! (<= verification-level verification-level-institutional) err-unauthorized)
    
    ;; Check if already verified at this level
    (let
      (
        (current-verification (get-investor-verification investor))
        (verification-period (var-get default-verification-period))
                (expiry-date (+ stacks-block-height verification-period))
      )
      (match current-verification
        existing-data
          ;; Allow re-verification or upgrades
          (begin
            (map-set investor-verification
              { investor: investor }
              {
                verification-level: verification-level,
                jurisdiction: jurisdiction,
                verification-date: stacks-block-height,
                expiry-date: expiry-date,
                verifier: tx-sender,
                accredited-investor: accredited-investor,
                institutional-investor: institutional-investor,
                metadata-hash: metadata-hash
              }
            )
            (ok true)
          )
        ;; New verification
        (begin
          (map-set investor-verification
            { investor: investor }
            {
              verification-level: verification-level,
              jurisdiction: jurisdiction,
              verification-date: stacks-block-height,
              expiry-date: expiry-date,
              verifier: tx-sender,
              accredited-investor: accredited-investor,
              institutional-investor: institutional-investor,
              metadata-hash: metadata-hash
            }
          )
          (ok true)
        )
      )
    )
  )
)

(define-public (revoke-verification (investor principal))
  (begin
    (asserts! (or 
      (is-eq tx-sender contract-owner)
      (is-compliance-officer tx-sender)
    ) err-unauthorized)
    
    (match (get-investor-verification investor)
      verification-data
        (begin
          (map-set investor-verification
            { investor: investor }
            (merge verification-data {
              verification-level: verification-level-none,
              expiry-date: stacks-block-height
            })
          )
          
          (print {
            action: "verification-revoked",
            investor: investor,
            revoked-by: tx-sender
          })
          
          (ok true)
        )
      err-not-verified
    )
  )
)

(define-public (check-transfer-compliance
  (transfer-id (buff 32))
  (from-investor principal)
  (to-investor principal)
  (amount uint)
  (studio-id uint)
)
  (let
    (
      (compliance-check (can-transfer from-investor to-investor amount studio-id))
    )
    ;; Record compliance check
    (map-set transfer-compliance
      { transfer-id: transfer-id }
      {
        from-investor: from-investor,
        to-investor: to-investor,
        amount: amount,
        studio-id: studio-id,
        compliance-checked: true,
        approved: compliance-check,
        approval-timestamp: stacks-block-height,
        compliance-officer: (if (is-compliance-officer tx-sender) (some tx-sender) none)
      }
    )
    
    (if compliance-check
      (ok true)
      err-transfer-blocked
    )
  )
)

(define-public (set-jurisdiction-restrictions
  (jurisdiction (string-ascii 3))
  (transfers-allowed bool)
  (max-investment-amount (optional uint))
  (cooling-off-period uint)
  (requires-enhanced-verification bool)
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set jurisdiction-restrictions
      { jurisdiction: jurisdiction }
      {
        transfers-allowed: transfers-allowed,
        max-investment-amount: max-investment-amount,
        cooling-off-period: cooling-off-period,
        requires-enhanced-verification: requires-enhanced-verification
      }
    )
    
    (ok true)
  )
)

(define-public (authorize-compliance-officer
  (officer principal)
  (jurisdiction (optional (string-ascii 3)))
  (verification-levels (list 4 uint))
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set compliance-officers
      { officer: officer }
      {
        authorized: true,
        jurisdiction: jurisdiction,
        verification-levels: verification-levels
      }
    )
    
    (ok true)
  )
)

(define-public (revoke-compliance-officer (officer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-delete compliance-officers { officer: officer })
    
    (ok true)
  )
)

(define-public (restrict-entity
  (entity principal)
  (restriction-type (string-ascii 20))
  (notes (optional (string-ascii 200)))
)
  (begin
    (asserts! (or 
      (is-eq tx-sender contract-owner)
      (is-compliance-officer tx-sender)
    ) err-unauthorized)
    
    (map-set restricted-entities
      { entity: entity }
      {
        restricted: true,
        restriction-type: restriction-type,
        restriction-date: stacks-block-height,
        notes: notes
      }
    )
    
    (print {
      action: "entity-restricted",
      entity: entity,
      restriction-type: restriction-type,
      restricted-by: tx-sender
    })
    
    (ok true)
  )
)

(define-public (unrestrict-entity (entity principal))
  (begin
    (asserts! (or 
      (is-eq tx-sender contract-owner)
      (is-compliance-officer tx-sender)
    ) err-unauthorized)
    
    (map-delete restricted-entities { entity: entity })
    
    (print {
      action: "entity-unrestricted",
      entity: entity,
      unrestricted-by: tx-sender
    })
    
    (ok true)
  )
)

(define-public (submit-regulatory-report
  (reporting-period uint)
  (total-investors uint)
  (total-volume uint)
  (jurisdictions (list 10 (string-ascii 3)))
)
  (let
    (
      (report-id (var-get next-report-id))
    )
    (asserts! (or 
      (is-eq tx-sender contract-owner)
      (is-compliance-officer tx-sender)
    ) err-unauthorized)
    
    (map-set regulatory-reports
      { report-id: report-id }
      {
        reporting-period: reporting-period,
        total-investors: total-investors,
        total-volume: total-volume,
        jurisdictions: jurisdictions,
        submitted-date: stacks-block-height,
        submitted-by: tx-sender
      }
    )
    
    (var-set next-report-id (+ report-id u1))
    
    (print {
      action: "regulatory-report-submitted",
      report-id: report-id,
      reporting-period: reporting-period,
      submitted-by: tx-sender
    })
    
    (ok report-id)
  )
)

;; Administrative functions
(define-public (pause-compliance)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set compliance-paused true)
    (ok true)
  )
)

(define-public (resume-compliance)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set compliance-paused false)
    (ok true)
  )
)

(define-public (set-verification-period (new-period uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set default-verification-period new-period)
    (ok true)
  )
)

(define-public (emergency-override-transfer
  (transfer-id (buff 32))
  (approved bool)
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (match (map-get? transfer-compliance { transfer-id: transfer-id })
      transfer-data
        (begin
          (map-set transfer-compliance
            { transfer-id: transfer-id }
            (merge transfer-data {
              approved: approved,
              approval-timestamp: stacks-block-height,
              compliance-officer: (some tx-sender)
            })
          )
          
          (print {
            action: "transfer-override",
            transfer-id: transfer-id,
            approved: approved,
            overridden-by: tx-sender
          })
          
          (ok true)
        )
      err-not-found
    )
  )
)