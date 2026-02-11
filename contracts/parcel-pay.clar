;; ParcelPay - Blockchain Postal Payments Smart Contract
;; A decentralized system for tokenized remittance for parcels

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PARCEL-NOT-FOUND (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-INVALID-STATUS (err u103))
(define-constant ERR-ALREADY-DELIVERED (err u104))
(define-constant ERR-PAYMENT-FAILED (err u105))
(define-constant ERR-REFUND-FAILED (err u106))
(define-constant ERR-NOT-OPERATOR (err u107))
(define-constant ERR-INVALID-WEIGHT (err u108))
(define-constant ERR-INVALID-DESTINATION (err u109))
(define-constant ERR-PARCEL-ALREADY-CANCELLED (err u110))
(define-constant ERR-CANNOT-REFUND-DELIVERED (err u111))
(define-constant ERR-INVALID-FEE (err u112))

;; Status constants
(define-constant STATUS-PENDING u0)
(define-constant STATUS-IN-TRANSIT u1)
(define-constant STATUS-DELIVERED u2)
(define-constant STATUS-CANCELLED u3)

;; Platform configuration
(define-data-var platform-fee-percentage uint u2) ;; 2% default fee
(define-data-var total-parcels uint u0)
(define-data-var total-revenue uint u0)
(define-data-var contract-paused bool false)

;; Data maps
(define-map parcels
  uint
  {
    sender: principal,
    recipient: principal,
    payment-amount: uint,
    weight: uint,
    destination: (string-ascii 100),
    status: uint,
    created-at: uint,
    delivered-at: (optional uint),
    operator: (optional principal)
  }
)

(define-map operators principal bool)
(define-map user-parcel-count principal uint)
(define-map recipient-parcel-count principal uint)

;; Private functions

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percentage)) u100)
)

(define-private (calculate-net-amount (amount uint))
  (- amount (calculate-platform-fee amount))
)

(define-private (is-valid-status-transition (current-status uint) (new-status uint))
  (or
    ;; Pending can go to in-transit or cancelled
    (and (is-eq current-status STATUS-PENDING)
         (or (is-eq new-status STATUS-IN-TRANSIT)
             (is-eq new-status STATUS-CANCELLED)))
    ;; In-transit can go to delivered or cancelled
    (and (is-eq current-status STATUS-IN-TRANSIT)
         (or (is-eq new-status STATUS-DELIVERED)
             (is-eq new-status STATUS-CANCELLED)))
  )
)

(define-private (increment-user-count (user principal))
  (let ((current-count (default-to u0 (map-get? user-parcel-count user))))
    (map-set user-parcel-count user (+ current-count u1))
  )
)

(define-private (increment-recipient-count (recipient principal))
  (let ((current-count (default-to u0 (map-get? recipient-parcel-count recipient))))
    (map-set recipient-parcel-count recipient (+ current-count u1))
  )
)

;; Read-only functions

(define-read-only (get-parcel-info (parcel-id uint))
  (ok (map-get? parcels parcel-id))
)

(define-read-only (get-parcel-status (parcel-id uint))
  (match (map-get? parcels parcel-id)
    parcel (ok (get status parcel))
    ERR-PARCEL-NOT-FOUND
  )
)

(define-read-only (get-total-parcels)
  (ok (var-get total-parcels))
)

(define-read-only (is-operator (address principal))
  (default-to false (map-get? operators address))
)

(define-read-only (calculate-total-cost (payment-amount uint))
  (let (
    (fee (calculate-platform-fee payment-amount))
    (total (+ payment-amount fee))
  )
    (ok { payment: payment-amount, fee: fee, total: total })
  )
)

(define-read-only (get-platform-fee)
  (ok (var-get platform-fee-percentage))
)

(define-read-only (get-total-revenue)
  (ok (var-get total-revenue))
)

(define-read-only (get-user-parcel-count (user principal))
  (ok (default-to u0 (map-get? user-parcel-count user)))
)

(define-read-only (get-recipient-parcel-count (recipient principal))
  (ok (default-to u0 (map-get? recipient-parcel-count recipient)))
)

(define-read-only (is-contract-paused)
  (ok (var-get contract-paused))
)

;; Public functions

(define-public (create-parcel (recipient principal) (weight uint) (destination (string-ascii 100)) (payment-amount uint))
  (let (
    (parcel-id (+ (var-get total-parcels) u1))
    (fee (calculate-platform-fee payment-amount))
    (total-cost (+ payment-amount fee))
  )
    ;; Validations
    (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
    (asserts! (> payment-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> weight u0) ERR-INVALID-WEIGHT)
    (asserts! (> (len destination) u0) ERR-INVALID-DESTINATION)
    
    ;; Transfer payment + fee from sender
    (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))
    
    ;; Store parcel information
    (map-set parcels parcel-id {
      sender: tx-sender,
      recipient: recipient,
      payment-amount: payment-amount,
      weight: weight,
      destination: destination,
      status: STATUS-PENDING,
      created-at: stacks-block-height,
      delivered-at: none,
      operator: none
    })
    
    ;; Update counters
    (var-set total-parcels parcel-id)
    (increment-user-count tx-sender)
    (increment-recipient-count recipient)
    
    (ok parcel-id)
  )
)

(define-public (confirm-delivery (parcel-id uint))
  (let (
    (parcel (unwrap! (map-get? parcels parcel-id) ERR-PARCEL-NOT-FOUND))
    (payment-amount (get payment-amount parcel))
    (recipient (get recipient parcel))
    (current-status (get status parcel))
    (fee (calculate-platform-fee payment-amount))
  )
    ;; Validations
    (asserts! (or (is-eq tx-sender (get sender parcel))
                  (is-eq tx-sender recipient)
                  (is-operator tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq current-status STATUS-IN-TRANSIT) ERR-INVALID-STATUS)
    
    ;; Update parcel status
    (map-set parcels parcel-id (merge parcel {
      status: STATUS-DELIVERED,
      delivered-at: (some stacks-block-height)
    }))
    
    ;; Transfer payment to recipient
    (try! (as-contract (stx-transfer? payment-amount tx-sender recipient)))
    
    ;; Add fee to revenue
    (var-set total-revenue (+ (var-get total-revenue) fee))
    
    (ok true)
  )
)

(define-public (request-refund (parcel-id uint))
  (let (
    (parcel (unwrap! (map-get? parcels parcel-id) ERR-PARCEL-NOT-FOUND))
    (sender (get sender parcel))
    (payment-amount (get payment-amount parcel))
    (current-status (get status parcel))
    (fee (calculate-platform-fee payment-amount))
    (total-refund (+ payment-amount fee))
  )
    ;; Validations
    (asserts! (is-eq tx-sender sender) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq current-status STATUS-PENDING)
                  (is-eq current-status STATUS-CANCELLED)) ERR-CANNOT-REFUND-DELIVERED)
    
    ;; Update status to cancelled
    (map-set parcels parcel-id (merge parcel {
      status: STATUS-CANCELLED
    }))
    
    ;; Refund payment + fee to sender
    (try! (as-contract (stx-transfer? total-refund tx-sender sender)))
    
    (ok true)
  )
)

(define-public (update-parcel-status (parcel-id uint) (new-status uint) (assigned-operator (optional principal)))
  (let (
    (parcel (unwrap! (map-get? parcels parcel-id) ERR-PARCEL-NOT-FOUND))
    (current-status (get status parcel))
  )
    ;; Only operators can update status
    (asserts! (is-operator tx-sender) ERR-NOT-OPERATOR)
    
    ;; Validate status transition
    (asserts! (is-valid-status-transition current-status new-status) ERR-INVALID-STATUS)
    
    ;; Update parcel
    (map-set parcels parcel-id (merge parcel {
      status: new-status,
      operator: assigned-operator
    }))
    
    (ok true)
  )
)

(define-public (set-operator (operator principal) (authorized bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set operators operator authorized)
    (ok true)
  )
)

(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-fee u10) ERR-INVALID-FEE) ;; Max 10% fee
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)

(define-public (toggle-contract-pause)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok true)
  )
)

(define-public (withdraw-revenue (amount uint))
  (let (
    (current-revenue (var-get total-revenue))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= amount current-revenue) ERR-INVALID-AMOUNT)
    
    (try! (as-contract (stx-transfer? amount tx-sender CONTRACT-OWNER)))
    (var-set total-revenue (- current-revenue amount))
    
    (ok true)
  )
)

(define-public (cancel-parcel (parcel-id uint))
  (let (
    (parcel (unwrap! (map-get? parcels parcel-id) ERR-PARCEL-NOT-FOUND))
    (current-status (get status parcel))
  )
    (asserts! (or (is-eq tx-sender (get sender parcel))
                  (is-operator tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq current-status STATUS-PENDING) ERR-INVALID-STATUS)
    
    (map-set parcels parcel-id (merge parcel {
      status: STATUS-CANCELLED
    }))
    
    (ok true)
  )
)

;; title: parcel-pay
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

