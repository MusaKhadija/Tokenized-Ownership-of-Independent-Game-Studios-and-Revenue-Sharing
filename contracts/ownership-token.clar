;; Ownership Token Contract
;;
;; SIP-010 compliant fungible token implementation for tokenized ownership
;; of game studios. This contract provides core tokenized ownership functionality
;; with transfer restrictions, lock periods, and dividend distribution integration.
;;
;; Features:
;; - SIP-010 standard compliance
;; - Transfer restrictions based on compliance status
;; - Lock periods and vesting schedules
;; - Dividend distribution integration
;; - Voting power calculation
;; - Burn and mint capabilities

;; Import the SIP-010 trait
(impl-trait .sip-010-trait.sip-010-trait)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u3001))
(define-constant ERR-INSUFFICIENT-BALANCE (err u3002))
(define-constant ERR-TRANSFER-RESTRICTED (err u3003))
(define-constant ERR-TOKEN-LOCKED (err u3004))
(define-constant ERR-INVALID-AMOUNT (err u3005))
(define-constant ERR-INVALID-RECIPIENT (err u3006))
(define-constant ERR-MINT-LIMIT-EXCEEDED (err u3007))
(define-constant ERR-BURN-NOT-ALLOWED (err u3008))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant TOKEN-NAME "Studio Ownership Token")
(define-constant TOKEN-SYMBOL "SOT")
(define-constant TOKEN-DECIMALS u6)
(define-constant TOKEN-URI u"https://tokenized-studios.com/metadata")
(define-constant MAX-SUPPLY u1000000000000) ;; 1 million tokens with 6 decimals

;; Data variables
(define-data-var total-supply uint u0)
(define-data-var token-paused bool false)
(define-data-var minting-enabled bool true)
(define-data-var burning-enabled bool true)

;; Token balances
(define-map balances
  { account: principal }
  { balance: uint }
)

;; Token locks (for vesting and restrictions)
(define-map token-locks
  { account: principal }
  {
    locked-amount: uint,
    unlock-block: uint,
    lock-reason: (string-ascii 50)
  }
)

;; Approved minters
(define-map approved-minters
  { minter: principal }
  { authorized: bool }
)

;; Approved burners
(define-map approved-burners
  { burner: principal }
  { authorized: bool }
)

;; Transfer allowances (for delegation)
(define-map allowances
  { owner: principal, spender: principal }
  { allowance: uint }
)

;; Initialize contract owner as approved minter and burner
(map-set approved-minters { minter: CONTRACT-OWNER } { authorized: true })
(map-set approved-burners { burner: CONTRACT-OWNER } { authorized: true })

;; Read-only functions

;; Get token name
;; @returns: token name
(define-read-only (get-name)
  (ok TOKEN-NAME)
)

;; Get token symbol
;; @returns: token symbol
(define-read-only (get-symbol)
  (ok TOKEN-SYMBOL)
)

;; Get token decimals
;; @returns: number of decimal places
(define-read-only (get-decimals)
  (ok TOKEN-DECIMALS)
)

;; Get token balance for an account
;; @param account: principal to check balance for
;; @returns: balance amount
(define-read-only (get-balance (account principal))
  (ok (default-to u0 (get balance (map-get? balances { account: account }))))
)

;; Get total token supply
;; @returns: total supply amount
(define-read-only (get-total-supply)
  (ok (var-get total-supply))
)

;; Get token URI
;; @returns: metadata URI
(define-read-only (get-token-uri)
  (ok (some TOKEN-URI))
)

;; Get available balance (total balance minus locked amount)
;; @param account: principal to check
;; @returns: available balance
(define-read-only (get-available-balance (account principal))
  (let
    (
      (total-balance (default-to u0 (get balance (map-get? balances { account: account }))))
      (lock-data (map-get? token-locks { account: account }))
    )
    (match lock-data
      lock-info
        (if (> block-height (get unlock-block lock-info))
          total-balance
          (if (>= total-balance (get locked-amount lock-info))
            (- total-balance (get locked-amount lock-info))
            u0
          )
        )
      total-balance
    )
  )
)

;; Check if tokens are locked for an account
;; @param account: principal to check
;; @returns: lock information or none
(define-read-only (get-token-lock (account principal))
  (map-get? token-locks { account: account })
)

;; Check if principal is approved minter
;; @param minter: principal to check
;; @returns: true if authorized, false otherwise
(define-read-only (is-approved-minter (minter principal))
  (default-to false (get authorized (map-get? approved-minters { minter: minter })))
)

;; Check if principal is approved burner
;; @param burner: principal to check
;; @returns: true if authorized, false otherwise
(define-read-only (is-approved-burner (burner principal))
  (default-to false (get authorized (map-get? approved-burners { burner: burner })))
)

;; Private functions

;; Set balance for an account
;; @param account: principal to set balance for
;; @param new-balance: new balance amount
;; @returns: true
(define-private (set-balance (account principal) (new-balance uint))
  (begin
    (map-set balances { account: account } { balance: new-balance })
    true
  )
)

;; Check transfer eligibility using compliance contract
;; @param from: sender principal
;; @param to: recipient principal
;; @param amount: transfer amount
;; @returns: true if eligible, false otherwise
(define-private (check-transfer-compliance (from principal) (to principal) (amount uint))
  (contract-call? .compliance is-transfer-eligible from to amount)
)

;; Public functions

;; Transfer tokens between accounts
;; @param amount: number of tokens to transfer
;; @param sender: principal sending the tokens
;; @param recipient: principal receiving the tokens
;; @param memo: optional memo for the transfer
;; @returns: (response bool uint) - success or error
(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
  (let
    (
      (sender-balance (unwrap! (get-balance sender) ERR-INSUFFICIENT-BALANCE))
      (sender-available (get-available-balance sender))
    )
    ;; Validate inputs
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (not (is-eq sender recipient)) ERR-INVALID-RECIPIENT)
    (asserts! (not (var-get token-paused)) ERR-TRANSFER-RESTRICTED)
    
    ;; Check authorization (sender must be tx-sender or have allowance)
    (asserts! (or (is-eq tx-sender sender) 
                  (>= (default-to u0 (get allowance (map-get? allowances { owner: sender, spender: tx-sender }))) amount))
              ERR-NOT-AUTHORIZED)
    
    ;; Check available balance (considering locks)
    (asserts! (>= sender-available amount) ERR-TOKEN-LOCKED)
    
    ;; Check compliance
    (asserts! (check-transfer-compliance sender recipient amount) ERR-TRANSFER-RESTRICTED)
    
    ;; Update balances
    (unwrap! (get-balance recipient) ERR-INVALID-RECIPIENT)
    (let ((recipient-balance (unwrap! (get-balance recipient) ERR-INVALID-RECIPIENT)))
      (set-balance sender (- sender-balance amount))
      (set-balance recipient (+ recipient-balance amount))
    )
    
    ;; Update allowance if using delegation
    (if (not (is-eq tx-sender sender))
      (let ((current-allowance (default-to u0 (get allowance (map-get? allowances { owner: sender, spender: tx-sender })))))
        (map-set allowances 
          { owner: sender, spender: tx-sender } 
          { allowance: (- current-allowance amount) }
        )
      )
      true
    )
    
    ;; Print transfer event
    (print {
      event: "transfer",
      from: sender,
      to: recipient,
      amount: amount,
      memo: memo
    })
    
    (ok true)
  )
)

;; Mint new tokens (approved minters only)
;; @param amount: number of tokens to mint
;; @param recipient: principal to receive the tokens
;; @returns: (response bool uint) - success or error
(define-public (mint (amount uint) (recipient principal))
  (let
    (
      (current-supply (var-get total-supply))
      (recipient-balance (unwrap! (get-balance recipient) ERR-INVALID-RECIPIENT))
    )
    ;; Check authorization and limits
    (asserts! (is-approved-minter tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (var-get minting-enabled) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= (+ current-supply amount) MAX-SUPPLY) ERR-MINT-LIMIT-EXCEEDED)
    
    ;; Update balances and supply
    (set-balance recipient (+ recipient-balance amount))
    (var-set total-supply (+ current-supply amount))
    
    ;; Print mint event
    (print {
      event: "mint",
      to: recipient,
      amount: amount
    })
    
    (ok true)
  )
)

;; Burn tokens (approved burners only)
;; @param amount: number of tokens to burn
;; @param from: principal to burn tokens from
;; @returns: (response bool uint) - success or error
(define-public (burn (amount uint) (from principal))
  (let
    (
      (current-supply (var-get total-supply))
      (from-balance (unwrap! (get-balance from) ERR-INSUFFICIENT-BALANCE))
      (from-available (get-available-balance from))
    )
    ;; Check authorization and limits
    (asserts! (is-approved-burner tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (var-get burning-enabled) ERR-BURN-NOT-ALLOWED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= from-available amount) ERR-TOKEN-LOCKED)
    
    ;; Update balances and supply
    (set-balance from (- from-balance amount))
    (var-set total-supply (- current-supply amount))
    
    ;; Print burn event
    (print {
      event: "burn",
      from: from,
      amount: amount
    })
    
    (ok true)
  )
)

;; Lock tokens for an account (approved minters only)
;; @param account: principal to lock tokens for
;; @param amount: number of tokens to lock
;; @param unlock-block: block height when tokens unlock
;; @param reason: reason for locking
;; @returns: (response bool uint) - success or error
(define-public (lock-tokens (account principal) (amount uint) (unlock-block uint) (reason (string-ascii 50)))
  (let
    (
      (account-balance (unwrap! (get-balance account) ERR-INSUFFICIENT-BALANCE))
    )
    ;; Check authorization
    (asserts! (is-approved-minter tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= account-balance amount) ERR-INSUFFICIENT-BALANCE)
    (asserts! (> unlock-block block-height) ERR-INVALID-AMOUNT)
    
    ;; Set lock
    (map-set token-locks
      { account: account }
      {
        locked-amount: amount,
        unlock-block: unlock-block,
        lock-reason: reason
      }
    )
    
    (ok true)
  )
)

;; Unlock tokens for an account (approved minters only or after unlock block)
;; @param account: principal to unlock tokens for
;; @returns: (response bool uint) - success or error
(define-public (unlock-tokens (account principal))
  (let
    (
      (lock-data (unwrap! (map-get? token-locks { account: account }) ERR-TOKEN-LOCKED))
    )
    ;; Check authorization or time
    (asserts! (or (is-approved-minter tx-sender) (> block-height (get unlock-block lock-data))) ERR-NOT-AUTHORIZED)
    
    ;; Remove lock
    (map-delete token-locks { account: account })
    
    (ok true)
  )
)

;; Add approved minter (contract owner only)
;; @param new-minter: principal to grant minting privileges
;; @returns: (response bool uint) - success or error
(define-public (add-approved-minter (new-minter principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set approved-minters { minter: new-minter } { authorized: true })
    (ok true)
  )
)

;; Remove approved minter (contract owner only)
;; @param minter-to-remove: principal to revoke minting privileges
;; @returns: (response bool uint) - success or error
(define-public (remove-approved-minter (minter-to-remove principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set approved-minters { minter: minter-to-remove } { authorized: false })
    (ok true)
  )
)

;; Add approved burner (contract owner only)
;; @param new-burner: principal to grant burning privileges
;; @returns: (response bool uint) - success or error
(define-public (add-approved-burner (new-burner principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set approved-burners { burner: new-burner } { authorized: true })
    (ok true)
  )
)

;; Remove approved burner (contract owner only)
;; @param burner-to-remove: principal to revoke burning privileges
;; @returns: (response bool uint) - success or error
(define-public (remove-approved-burner (burner-to-remove principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set approved-burners { burner: burner-to-remove } { authorized: false })
    (ok true)
  )
)

;; Pause token transfers (contract owner only)
;; @returns: (response bool uint) - success or error
(define-public (pause-token)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set token-paused true)
    (ok true)
  )
)

;; Unpause token transfers (contract owner only)
;; @returns: (response bool uint) - success or error
(define-public (unpause-token)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set token-paused false)
    (ok true)
  )
)
