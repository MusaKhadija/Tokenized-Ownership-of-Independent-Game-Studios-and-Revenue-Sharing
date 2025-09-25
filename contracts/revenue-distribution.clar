;; Revenue Distribution Contract
;; Automated revenue sharing system for tokenized game studios
;; Handles revenue reporting, verification, and distribution to token holders

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-unauthorized (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-already-distributed (err u103))
(define-constant err-not-found (err u104))
(define-constant err-already-verified (err u105))
(define-constant err-insufficient-verifications (err u106))

;; Required verifications for revenue reports
(define-constant required-verifications u3)

;; Data variables
(define-data-var next-report-id uint u1)
(define-data-var total-revenue-distributed uint u0)

;; Revenue report structure
(define-map revenue-reports
  { report-id: uint }
  {
    studio-id: uint,
    reporting-period: uint,
    gross-revenue: uint,
    net-revenue: uint,
    reporter: principal,
    timestamp: uint,
    verified: bool,
    distributed: bool,
    verification-count: uint,
    metadata-uri: (optional (string-ascii 200))
  }
)

;; Verification tracking
(define-map report-verifications
  { report-id: uint, verifier: principal }
  { verified: bool, timestamp: uint }
)

;; Authorized verifiers for revenue reports
(define-map authorized-verifiers
  { verifier: principal }
  { authorized: bool, studio-id: (optional uint) }
)

;; Distribution tracking
(define-map distributions
  { report-id: uint }
  {
    total-amount: uint,
    distribution-date: uint,
    token-holders-count: uint,
    distribution-complete: bool
  }
)

;; Individual holder distributions
(define-map holder-distributions
  { report-id: uint, holder: principal }
  {
    amount: uint,
    claimed: bool,
    claim-date: (optional uint)
  }
)

;; Studio-specific settings
(define-map studio-settings
  { studio-id: uint }
  {
    revenue-share-percentage: uint, ;; Percentage of revenue shared (basis points)
    distribution-fee: uint,         ;; Platform fee (basis points)
    auto-distribute: bool,
    min-distribution-amount: uint
  }
)

;; Read-only functions
(define-read-only (get-revenue-report (report-id uint))
  (map-get? revenue-reports { report-id: report-id })
)

(define-read-only (get-distribution-info (report-id uint))
  (map-get? distributions { report-id: report-id })
)

(define-read-only (get-holder-distribution (report-id uint) (holder principal))
  (map-get? holder-distributions { report-id: report-id, holder: holder })
)

(define-read-only (get-studio-settings (studio-id uint))
  (default-to
    {
      revenue-share-percentage: u8000, ;; 80% default
      distribution-fee: u500,          ;; 5% default
      auto-distribute: false,
      min-distribution-amount: u1000000 ;; Minimum 1 STX equivalent
    }
    (map-get? studio-settings { studio-id: studio-id })
  )
)

(define-read-only (is-authorized-verifier (verifier principal))
  (default-to false 
    (get authorized (map-get? authorized-verifiers { verifier: verifier }))
  )
)

(define-read-only (get-verification-status (report-id uint) (verifier principal))
  (map-get? report-verifications { report-id: report-id, verifier: verifier })
)

(define-read-only (get-total-revenue-distributed)
  (var-get total-revenue-distributed)
)

(define-read-only (calculate-distribution-amount (studio-id uint) (gross-revenue uint))
  (let
    (
      (settings (get-studio-settings studio-id))
      (share-percentage (get revenue-share-percentage settings))
      (fee-percentage (get distribution-fee settings))
      (distributable-amount (/ (* gross-revenue share-percentage) u10000))
      (platform-fee (/ (* distributable-amount fee-percentage) u10000))
      (net-distribution (- distributable-amount platform-fee))
    )
    {
      gross-revenue: gross-revenue,
      distributable-amount: distributable-amount,
      platform-fee: platform-fee,
      net-distribution: net-distribution
    }
  )
)

;; Public functions
(define-public (report-revenue 
  (studio-id uint)
  (reporting-period uint)
  (gross-revenue uint)
  (net-revenue uint)
  (metadata-uri (optional (string-ascii 200)))
)
  (let
    (
      (report-id (var-get next-report-id))
    )
    ;; Validation
    (asserts! (> gross-revenue u0) err-invalid-amount)
    (asserts! (>= gross-revenue net-revenue) err-invalid-amount)
    
    ;; Create revenue report
    (map-set revenue-reports
      { report-id: report-id }
      {
        studio-id: studio-id,
        reporting-period: reporting-period,
        gross-revenue: gross-revenue,
        net-revenue: net-revenue,
        reporter: tx-sender,
        timestamp: stacks-block-height,
        verified: false,
        distributed: false,
        verification-count: u0,
        metadata-uri: metadata-uri
      }
    )
    
    ;; Update next report ID
    (var-set next-report-id (+ report-id u1))
    
    (print {
      action: "revenue-reported",
      report-id: report-id,
      studio-id: studio-id,
      gross-revenue: gross-revenue,
      net-revenue: net-revenue
    })
    
    (ok report-id)
  )
)

(define-public (verify-revenue-report (report-id uint))
  (begin
    ;; Check verifier authorization
    (asserts! (is-authorized-verifier tx-sender) err-unauthorized)
    
    ;; Check if already verified by this verifier
    (asserts! (is-none (get-verification-status report-id tx-sender)) err-already-verified)
    
    ;; Get report
    (match (get-revenue-report report-id)
      report-data
        (let
          (
            (current-verifications (get verification-count report-data))
            (new-verification-count (+ current-verifications u1))
          )
          ;; Record verification
          (map-set report-verifications
            { report-id: report-id, verifier: tx-sender }
            { verified: true, timestamp: stacks-block-height }
          )
          
          ;; Update report with new verification count
          (map-set revenue-reports
            { report-id: report-id }
            (merge report-data { 
              verification-count: new-verification-count,
              verified: (>= new-verification-count required-verifications)
            })
          )
          
          (print {
            action: "revenue-verified",
            report-id: report-id,
            verifier: tx-sender,
            verification-count: new-verification-count,
            fully-verified: (>= new-verification-count required-verifications)
          })
          
          (ok true)
        )
      err-not-found
    )
  )
)

(define-public (distribute-revenue (report-id uint))
  (match (get-revenue-report report-id)
    report-data
      (begin
        ;; Validations
        (asserts! (get verified report-data) err-insufficient-verifications)
        (asserts! (not (get distributed report-data)) err-already-distributed)
        
        (let
          (
            (studio-id (get studio-id report-data))
            (gross-revenue (get gross-revenue report-data))
            (distribution-calc (calculate-distribution-amount studio-id gross-revenue))
            (net-distribution (get net-distribution distribution-calc))
          )
          ;; Check minimum distribution amount
          (let
            (
              (settings (get-studio-settings studio-id))
              (min-amount (get min-distribution-amount settings))
            )
            (asserts! (>= net-distribution min-amount) err-invalid-amount)
            
            ;; Mark as distributed
            (map-set revenue-reports
              { report-id: report-id }
              (merge report-data { distributed: true })
            )
            
            ;; Create distribution record
            (map-set distributions
              { report-id: report-id }
              {
                total-amount: net-distribution,
                distribution-date: stacks-block-height,
                token-holders-count: u0, ;; Will be updated during actual distribution
                distribution-complete: false
              }
            )
            
            ;; Update total distributed
            (var-set total-revenue-distributed 
              (+ (var-get total-revenue-distributed) net-distribution))
            
            (print {
              action: "revenue-distributed",
              report-id: report-id,
              studio-id: studio-id,
              total-amount: net-distribution,
              platform-fee: (get platform-fee distribution-calc)
            })
            
            (ok net-distribution)
          )
        )
      )
    err-not-found
  )
)

(define-public (calculate-holder-distribution 
  (report-id uint) 
  (holder principal) 
  (holder-balance uint) 
  (total-supply uint)
)
  (match (get-distribution-info report-id)
    distribution-data
      (let
        (
          (total-amount (get total-amount distribution-data))
          (holder-share (/ (* holder-balance total-amount) total-supply))
        )
        (ok holder-share)
      )
    err-not-found
  )
)

(define-public (claim-distribution (report-id uint) (holder-balance uint) (total-supply uint))
  (let
    (
      (claimer tx-sender)
    )
    ;; Check if already claimed
    (asserts! (is-none (get-holder-distribution report-id claimer)) err-already-distributed)
    
    ;; Calculate distribution amount
    (let
      (
        (distribution-amount (unwrap-panic (calculate-holder-distribution report-id claimer holder-balance total-supply)))
      )
      ;; Record holder distribution
      (map-set holder-distributions
        { report-id: report-id, holder: claimer }
        {
          amount: distribution-amount,
          claimed: true,
          claim-date: (some stacks-block-height)
        }
      )
      
      (print {
        action: "distribution-claimed",
        report-id: report-id,
        holder: claimer,
        amount: distribution-amount
      })
      
      (ok distribution-amount)
    )
  )
)

;; Administrative functions
(define-public (authorize-verifier (verifier principal) (studio-id (optional uint)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-verifiers
      { verifier: verifier }
      { authorized: true, studio-id: studio-id }
    )
    (ok true)
  )
)

(define-public (revoke-verifier-authorization (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-delete authorized-verifiers { verifier: verifier })
    (ok true)
  )
)

(define-public (update-studio-settings 
  (studio-id uint)
  (revenue-share-percentage uint)
  (distribution-fee uint)
  (auto-distribute bool)
  (min-distribution-amount uint)
)
  (begin
    ;; Validation - percentages should be in basis points (max 10000 = 100%)
    (asserts! (<= revenue-share-percentage u10000) err-invalid-amount)
    (asserts! (<= distribution-fee u10000) err-invalid-amount)
    
    (map-set studio-settings
      { studio-id: studio-id }
      {
        revenue-share-percentage: revenue-share-percentage,
        distribution-fee: distribution-fee,
        auto-distribute: auto-distribute,
        min-distribution-amount: min-distribution-amount
      }
    )
    (ok true)
  )
)

(define-public (emergency-pause-distribution (report-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (get-revenue-report report-id)
      report-data
        (begin
          (map-set revenue-reports
            { report-id: report-id }
            (merge report-data { distributed: false })
          )
          (ok true)
        )
      err-not-found
    )
  )
)