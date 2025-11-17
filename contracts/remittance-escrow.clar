;; Cross-Border Remittance Escrow Contract
;; A decentralized escrow system for international money transfers with automatic release upon confirmation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-already-confirmed (err u105))
(define-constant err-already-completed (err u106))
(define-constant err-already-cancelled (err u107))
(define-constant err-insufficient-balance (err u108))
(define-constant err-transfer-failed (err u109))
(define-constant err-same-sender-recipient (err u110))
(define-constant err-contract-paused (err u111))
(define-constant err-invalid-confirmer (err u112))
(define-constant err-cannot-cancel-confirmed (err u113))

;; Status constants
(define-constant status-pending u0)
(define-constant status-confirmed u1)
(define-constant status-completed u2)
(define-constant status-cancelled u3)

;; Fee configuration (in basis points: 50 = 0.5%)
(define-constant default-platform-fee u50)
(define-constant basis-points u10000)

;; Data Variables
(define-data-var remittance-nonce uint u0)
(define-data-var platform-fee uint default-platform-fee)
(define-data-var total-fees-collected uint u0)
(define-data-var contract-paused bool false)

;; Data Maps
(define-map remittances
  uint
  {
    sender: principal,
    recipient: principal,
    amount: uint,
    fee-amount: uint,
    confirmer: principal,
    status: uint,
    created-at: uint,
    confirmed-at: (optional uint),
    completed-at: (optional uint)
  }
)

(define-map user-remittance-count principal uint)
(define-map user-total-sent principal uint)
(define-map user-total-received principal uint)

;; Read-only functions

(define-read-only (get-remittance (remittance-id uint))
  (map-get? remittances remittance-id)
)

(define-read-only (get-platform-fee)
  (var-get platform-fee)
)

(define-read-only (get-total-fees-collected)
  (var-get total-fees-collected)
)

(define-read-only (is-contract-paused)
  (var-get contract-paused)
)

(define-read-only (get-user-remittance-count (user principal))
  (default-to u0 (map-get? user-remittance-count user))
)

(define-read-only (get-user-total-sent (user principal))
  (default-to u0 (map-get? user-total-sent user))
)

(define-read-only (get-user-total-received (user principal))
  (default-to u0 (map-get? user-total-received user))
)

(define-read-only (calculate-fee (amount uint))
  (/ (* amount (var-get platform-fee)) basis-points)
)

(define-read-only (get-remittance-nonce)
  (var-get remittance-nonce)
)

(define-read-only (get-contract-owner)
  contract-owner
)

;; Private functions

(define-private (increment-user-remittance-count (user principal))
  (let
    ((current-count (get-user-remittance-count user)))
    (map-set user-remittance-count user (+ current-count u1))
  )
)

(define-private (update-user-total-sent (user principal) (amount uint))
  (let
    ((current-total (get-user-total-sent user)))
    (map-set user-total-sent user (+ current-total amount))
  )
)

(define-private (update-user-total-received (user principal) (amount uint))
  (let
    ((current-total (get-user-total-received user)))
    (map-set user-total-received user (+ current-total amount))
  )
)

;; Public functions

(define-public (create-remittance (amount uint) (recipient principal) (confirmer principal))
  (let
    (
      (remittance-id (+ (var-get remittance-nonce) u1))
      (fee (calculate-fee amount))
      (total-amount (+ amount fee))
    )
    ;; Validations
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (not (is-eq tx-sender recipient)) err-same-sender-recipient)
    (asserts! (not (is-eq tx-sender confirmer)) err-invalid-confirmer)
    (asserts! (not (is-eq recipient confirmer)) err-invalid-confirmer)
    (asserts! (>= (stx-get-balance tx-sender) total-amount) err-insufficient-balance)
    
    ;; Transfer funds to contract
    (try! (stx-transfer? total-amount tx-sender (as-contract tx-sender)))
    
    ;; Store remittance data
    (map-set remittances remittance-id
      {
        sender: tx-sender,
        recipient: recipient,
        amount: amount,
        fee-amount: fee,
        confirmer: confirmer,
        status: status-pending,
        created-at: burn-block-height,
        confirmed-at: none,
        completed-at: none
      }
    )
    
    ;; Update user statistics
    (increment-user-remittance-count tx-sender)
    (update-user-total-sent tx-sender amount)
    
    ;; Update nonce
    (var-set remittance-nonce remittance-id)
    
    (ok remittance-id)
  )
)

(define-public (confirm-remittance (remittance-id uint))
  (let
    (
      (remittance (unwrap! (get-remittance remittance-id) err-not-found))
    )
    ;; Validations
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (is-eq tx-sender (get confirmer remittance)) err-unauthorized)
    (asserts! (is-eq (get status remittance) status-pending) err-invalid-status)
    
    ;; Update remittance status
    (map-set remittances remittance-id
      (merge remittance {
        status: status-confirmed,
        confirmed-at: (some burn-block-height)
      })
    )
    
    (ok true)
  )
)

(define-public (release-funds (remittance-id uint))
  (let
    (
      (remittance (unwrap! (get-remittance remittance-id) err-not-found))
      (amount (get amount remittance))
      (fee (get fee-amount remittance))
      (recipient (get recipient remittance))
    )
    ;; Validations
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (or (is-eq tx-sender (get sender remittance)) 
                  (is-eq tx-sender (get confirmer remittance))
                  (is-eq tx-sender contract-owner)) err-unauthorized)
    (asserts! (is-eq (get status remittance) status-confirmed) err-invalid-status)
    
    ;; Transfer amount to recipient
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    
    ;; Update fee collection
    (var-set total-fees-collected (+ (var-get total-fees-collected) fee))
    
    ;; Update remittance status
    (map-set remittances remittance-id
      (merge remittance {
        status: status-completed,
        completed-at: (some burn-block-height)
      })
    )
    
    ;; Update recipient statistics
    (update-user-total-received recipient amount)
    
    (ok true)
  )
)

(define-public (cancel-remittance (remittance-id uint))
  (let
    (
      (remittance (unwrap! (get-remittance remittance-id) err-not-found))
      (amount (get amount remittance))
      (fee (get fee-amount remittance))
      (total-amount (+ amount fee))
      (sender (get sender remittance))
    )
    ;; Validations
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (or (is-eq tx-sender sender) (is-eq tx-sender contract-owner)) err-unauthorized)
    (asserts! (is-eq (get status remittance) status-pending) err-cannot-cancel-confirmed)
    
    ;; Return funds to sender
    (try! (as-contract (stx-transfer? total-amount tx-sender sender)))
    
    ;; Update remittance status
    (map-set remittances remittance-id
      (merge remittance {
        status: status-cancelled
      })
    )
    
    ;; Adjust sender statistics
    (update-user-total-sent sender (- (get-user-total-sent sender) amount))
    
    (ok true)
  )
)

;; Administrative functions

(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-invalid-amount) ;; Max 10%
    (var-set platform-fee new-fee)
    (ok true)
  )
)

(define-public (withdraw-fees (amount uint))
  (let
    (
      (available-fees (var-get total-fees-collected))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount available-fees) err-insufficient-balance)
    
    ;; Transfer fees to owner
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    
    ;; Update collected fees
    (var-set total-fees-collected (- available-fees amount))
    
    (ok true)
  )
)

(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused true)
    (ok true)
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused false)
    (ok true)
  )
)

;; Emergency function to release specific remittance (owner only)
(define-public (emergency-release (remittance-id uint))
  (let
    (
      (remittance (unwrap! (get-remittance remittance-id) err-not-found))
      (amount (get amount remittance))
      (fee (get fee-amount remittance))
      (total-amount (+ amount fee))
      (sender (get sender remittance))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (is-eq (get status remittance) status-completed)) err-already-completed)
    (asserts! (not (is-eq (get status remittance) status-cancelled)) err-already-cancelled)
    
    ;; Return full amount to sender
    (try! (as-contract (stx-transfer? total-amount tx-sender sender)))
    
    ;; Update remittance status
    (map-set remittances remittance-id
      (merge remittance {
        status: status-cancelled
      })
    )
    
    (ok true)
  )
)

;; title: remittance-escrow
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

