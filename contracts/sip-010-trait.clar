;; SIP-010 Fungible Token Standard Trait
;; 
;; This trait defines the standard interface for fungible tokens on the Stacks blockchain
;; following the SIP-010 specification. It provides the foundation for tokenized ownership
;; of game studios with standardized transfer, balance, and supply management functions.
;;
;; Reference: https://github.com/stacksgov/sips/blob/main/sips/sip-010/sip-010-fungible-token-standard.md

;; Define the SIP-010 fungible token trait
(define-trait sip-010-trait
  (
    ;; Transfer tokens from sender to recipient
    ;; @param amount: number of tokens to transfer (in micro-units)
    ;; @param sender: principal address sending the tokens
    ;; @param recipient: principal address receiving the tokens
    ;; @param memo: optional memo buffer for transaction metadata
    ;; @returns: (response bool uint) - success boolean or error code
    (transfer (uint principal principal (optional (buff 34))) (response bool uint))

    ;; Get the human-readable token name
    ;; @returns: (response (string-ascii 32) uint) - token name or error
    (get-name () (response (string-ascii 32) uint))

    ;; Get the token symbol/ticker
    ;; @returns: (response (string-ascii 32) uint) - token symbol or error
    (get-symbol () (response (string-ascii 32) uint))

    ;; Get the number of decimal places for token display
    ;; @returns: (response uint uint) - decimal places or error
    (get-decimals () (response uint uint))

    ;; Get the token balance for a specific account
    ;; @param who: principal address to check balance for
    ;; @returns: (response uint uint) - balance amount or error
    (get-balance (principal) (response uint uint))

    ;; Get the total supply of tokens in circulation
    ;; @returns: (response uint uint) - total supply or error
    (get-total-supply () (response uint uint))

    ;; Get the URI for token metadata (optional)
    ;; @returns: (response (optional (string-utf8 256)) uint) - metadata URI or error
    (get-token-uri () (response (optional (string-utf8 256)) uint))
  )
)
