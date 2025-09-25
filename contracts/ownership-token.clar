;; Ownership Token Contract (SIP-010 Implementation)
;; Fungible tokens representing ownership stakes in game studios
;; Enhanced with dividend distribution and governance features

(impl-trait .sip-010-trait.sip-010-trait)

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-sender-equals-recipient (err u103))
(define-constant err-transfer-restricted (err u104))
(define-constant err-unauthorized (err u105))

;; Token metadata
(define-constant token-name "Studio Ownership Token")
(define-constant token-symbol "SOT")
(define-constant token-decimals u6)

;; Data variables
(define-data-var token-uri (optional (string-utf8 256)) none)
(define-data-var total-supply uint u0)
(define-data-var studio-id uint u0)
(define-data-var transfer-restricted bool false)

;; Data maps
(define-map token-balances principal uint)
(define-map token-allowances { owner: principal, spender: principal } uint)

;; Compliance and restrictions
(define-map verified-investors principal bool)
(define-map transfer-restrictions principal bool)
(define-map lock-periods 
  { holder: principal }
  { unlock-height: uint, locked-amount: uint }
)

;; Dividend tracking
(define-map dividend-claims
  { holder: principal, distribution-id: uint }
  { claimed: bool, amount: uint }
)

(define-data-var current-distribution-id uint u0)
(define-data-var total-dividends-distributed uint u0)

;; SIP-010 Standard Functions
(define-read-only (get-name)
  (ok token-name)
)

(define-read-only (get-symbol)
  (ok token-symbol)
)

(define-read-only (get-decimals)
  (ok token-decimals)
)

(define-read-only (get-balance (who principal))
  (ok (default-to u0 (map-get? token-balances who)))
)

(define-read-only (get-total-supply)
  (ok (var-get total-supply))
)

(define-read-only (get-token-uri)
  (ok (var-get token-uri))
)

;; Enhanced read-only functions
(define-read-only (get-studio-id)
  (var-get studio-id)
)

(define-read-only (is-verified-investor (investor principal))
  (default-to false (map-get? verified-investors investor))
)

(define-read-only (get-locked-balance (holder principal))
  (default-to u0 (get locked-amount (map-get? lock-periods { holder: holder })))
)

(define-read-only (get-unlock-height (holder principal))
  (default-to u0 (get unlock-height (map-get? lock-periods { holder: holder })))
)

(define-read-only (get-transferable-balance (holder principal))
  (let
    (
      (total-balance (unwrap-panic (get-balance holder)))
      (locked-balance (get-locked-balance holder))
    )
    (ok (- total-balance locked-balance))
  )
)

(define-read-only (has-claimed-dividend (holder principal) (distribution-id uint))
  (default-to false 
    (get claimed (map-get? dividend-claims { holder: holder, distribution-id: distribution-id }))
  )
)

;; Transfer function with restrictions
(define-public (transfer 
  (amount uint) 
  (sender principal) 
  (recipient principal) 
  (memo (optional (buff 34)))
)
  (begin
    ;; Basic validations
    (asserts! (or (is-eq tx-sender sender) (is-eq contract-caller sender)) err-not-token-owner)
    (asserts! (not (is-eq sender recipient)) err-sender-equals-recipient)
    (asserts! (> amount u0) err-insufficient-balance)
    
    ;; Check if transfers are restricted
    (asserts! (not (var-get transfer-restricted)) err-transfer-restricted)
    
    ;; Check compliance for both sender and recipient
    (asserts! (is-verified-investor sender) err-transfer-restricted)
    (asserts! (is-verified-investor recipient) err-transfer-restricted)
    
    ;; Check sender has sufficient transferable balance
    (let
      (
        (sender-balance (unwrap-panic (get-balance sender)))
        (locked-amount (get-locked-balance sender))
        (transferable-amount (- sender-balance locked-amount))
      )
      (asserts! (>= transferable-amount amount) err-insufficient-balance)
      
      ;; Execute transfer
      (map-set token-balances sender (- sender-balance amount))
      (map-set token-balances recipient 
        (+ (unwrap-panic (get-balance recipient)) amount))
      
      (print {
        action: "transfer",
        sender: sender,
        recipient: recipient,
        amount: amount,
        memo: memo
      })
      
      (ok true)
    )
  )
)

;; Minting function (restricted to authorized contracts)
(define-public (mint (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> amount u0) err-insufficient-balance)
    
    ;; Update balances
    (map-set token-balances recipient 
      (+ (unwrap-panic (get-balance recipient)) amount))
    (var-set total-supply (+ (var-get total-supply) amount))
    
    (print {
      action: "mint",
      recipient: recipient,
      amount: amount
    })
    
    (ok true)
  )
)

;; Burning function
(define-public (burn (amount uint))
  (let
    (
      (sender tx-sender)
      (sender-balance (unwrap-panic (get-balance sender)))
    )
    (asserts! (>= sender-balance amount) err-insufficient-balance)
    
    ;; Update balances
    (map-set token-balances sender (- sender-balance amount))
    (var-set total-supply (- (var-get total-supply) amount))
    
    (print {
      action: "burn",
      sender: sender,
      amount: amount
    })
    
    (ok true)
  )
)

;; Compliance functions
(define-public (verify-investor (investor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set verified-investors investor true)
    (ok true)
  )
)

(define-public (revoke-investor-verification (investor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set verified-investors investor false)
    (ok true)
  )
)

;; Lock period functions
(define-public (set-lock-period (holder principal) (unlock-height uint) (locked-amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (>= (unwrap-panic (get-balance holder)) locked-amount) err-insufficient-balance)
    
    (map-set lock-periods
      { holder: holder }
      { unlock-height: unlock-height, locked-amount: locked-amount }
    )
    (ok true)
  )
)

(define-public (unlock-tokens (holder principal))
  (begin
    (match (map-get? lock-periods { holder: holder })
      lock-data
        (begin
          (asserts! (>= block-height (get unlock-height lock-data)) err-transfer-restricted)
          (map-delete lock-periods { holder: holder })
          (ok true)
        )
      (ok true) ;; No lock period exists
    )
  )
)

;; Dividend functions
(define-public (distribute-dividends (distribution-amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> distribution-amount u0) err-insufficient-balance)
    
    (let
      (
        (distribution-id (+ (var-get current-distribution-id) u1))
      )
      (var-set current-distribution-id distribution-id)
      (var-set total-dividends-distributed 
        (+ (var-get total-dividends-distributed) distribution-amount))
      
      (print {
        action: "dividend-distribution",
        distribution-id: distribution-id,
        amount: distribution-amount,
        total-supply: (var-get total-supply)
      })
      
      (ok distribution-id)
    )
  )
)

(define-public (claim-dividends (distribution-id uint))
  (let
    (
      (claimer tx-sender)
      (claimer-balance (unwrap-panic (get-balance claimer)))
      (total-supply-at-claim (var-get total-supply))
    )
    (asserts! (> claimer-balance u0) err-insufficient-balance)
    (asserts! (not (has-claimed-dividend claimer distribution-id)) err-unauthorized)
    
    ;; Calculate dividend amount (simplified - would need actual distribution amount from storage)
    (let
      (
        ;; This is a simplified calculation - in practice, you'd store distribution details
        (dividend-amount (/ (* claimer-balance u1000000) total-supply-at-claim))
      )
      (map-set dividend-claims
        { holder: claimer, distribution-id: distribution-id }
        { claimed: true, amount: dividend-amount }
      )
      
      (print {
        action: "dividend-claim",
        holder: claimer,
        distribution-id: distribution-id,
        amount: dividend-amount
      })
      
      (ok dividend-amount)
    )
  )
)

;; Administrative functions
(define-public (set-token-uri (new-uri (optional (string-utf8 256))))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set token-uri new-uri)
    (ok true)
  )
)

(define-public (set-studio-id (new-studio-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set studio-id new-studio-id)
    (ok true)
  )
)

(define-public (toggle-transfer-restriction)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set transfer-restricted (not (var-get transfer-restricted)))
    (ok (var-get transfer-restricted))
  )
)