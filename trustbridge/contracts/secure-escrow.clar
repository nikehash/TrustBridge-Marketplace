
;; title: secure-escrow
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

;; TrustBridge Marketplace - Secure Escrow Contract
;; A decentralized escrow system for secure peer-to-peer transactions

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-INVALID-STATE (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-ALREADY-EXISTS (err u104))
(define-constant ERR-EXPIRED (err u105))
(define-constant ERR-INVALID-INPUT (err u106))
(define-constant ERR-DISPUTED (err u107))

;; Contract owner (arbiter)
(define-data-var contract-owner principal tx-sender)

;; Escrow counter
(define-data-var escrow-counter uint u0)

;; Platform fee (in basis points, 250 = 2.5%)
(define-data-var platform-fee uint u250)

;; Dispute resolution timeframe (blocks)
(define-data-var dispute-window uint u1440) ;; ~10 days

;; Constants
(define-constant MIN-AMOUNT u1000) ;; Minimum escrow amount
(define-constant MAX-DISPUTE-WINDOW u4320) ;; ~30 days max
(define-constant BASIS-POINTS u10000)

;; Escrow states
(define-constant STATE-CREATED u1)
(define-constant STATE-FUNDED u2)
(define-constant STATE-COMPLETED u3)
(define-constant STATE-DISPUTED u4)
(define-constant STATE-CANCELLED u5)

;; Escrow structure
(define-map escrows
  uint
  {
    buyer: principal,
    seller: principal,
    amount: uint,
    description: (string-ascii 200),
    state: uint,
    created-at: uint,
    expires-at: uint,
    dispute-reason: (optional (string-ascii 300)),
    arbiter-decision: (optional bool)
  }
)

;; User balances (for deposits and withdrawals)
(define-map user-balances principal uint)

;; Reputation system
(define-map user-reputation 
  principal 
  { completed-deals: uint, disputed-deals: uint, total-volume: uint }
)

;; Input validation helpers
(define-private (is-valid-principal (account principal))
  (not (is-eq account 'SP000000000000000000002Q6VF78))
)

(define-private (is-valid-description (desc (string-ascii 200)))
  (and (> (len desc) u0) (<= (len desc) u200))
)

(define-private (is-valid-dispute-reason (reason (string-ascii 300)))
  (and (> (len reason) u0) (<= (len reason) u300))
)

;; Get user balance
(define-read-only (get-balance (user principal))
  (default-to u0 (map-get? user-balances user))
)

;; Deposit funds to contract
(define-public (deposit (amount uint))
  (begin
    (asserts! (> amount u0) ERR-INVALID-INPUT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set user-balances tx-sender (+ (get-balance tx-sender) amount))
    (ok true)
  )
)

;; Withdraw funds from contract
(define-public (withdraw (amount uint))
  (let (
    (user-balance (get-balance tx-sender))
  )
    (asserts! (> amount u0) ERR-INVALID-INPUT)
    (asserts! (>= user-balance amount) ERR-INSUFFICIENT-FUNDS)
    (map-set user-balances tx-sender (- user-balance amount))
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    (ok true)
  )
)

;; Create new escrow
(define-public (create-escrow 
    (seller principal)
    (amount uint)
    (description (string-ascii 200))
    (duration-blocks uint))
  (let (
    (escrow-id (+ (var-get escrow-counter) u1))
    (current-block block-height)
  )
    ;; Input validation
    (asserts! (is-valid-principal seller) ERR-INVALID-INPUT)
    (asserts! (not (is-eq tx-sender seller)) ERR-INVALID-INPUT)
    (asserts! (>= amount MIN-AMOUNT) ERR-INVALID-INPUT)
    (asserts! (is-valid-description description) ERR-INVALID-INPUT)
    (asserts! (and (> duration-blocks u0) (<= duration-blocks MAX-DISPUTE-WINDOW)) ERR-INVALID-INPUT)
    
    (map-set escrows escrow-id {
      buyer: tx-sender,
      seller: seller,
      amount: amount,
      description: description,
      state: STATE-CREATED,
      created-at: current-block,
      expires-at: (+ current-block duration-blocks),
      dispute-reason: none,
      arbiter-decision: none
    })
    (var-set escrow-counter escrow-id)
    (ok escrow-id)
  )
)

;; Fund escrow (buyer deposits funds)
(define-public (fund-escrow (escrow-id uint))
  (let (
    (escrow (unwrap! (map-get? escrows escrow-id) ERR-NOT-FOUND))
    (buyer-balance (get-balance tx-sender))
  )
    (asserts! (is-eq tx-sender (get buyer escrow)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get state escrow) STATE-CREATED) ERR-INVALID-STATE)
    (asserts! (>= buyer-balance (get amount escrow)) ERR-INSUFFICIENT-FUNDS)
    (asserts! (<= block-height (get expires-at escrow)) ERR-EXPIRED)
    
    ;; Deduct from buyer balance
    (map-set user-balances tx-sender (- buyer-balance (get amount escrow)))
    
    ;; Update escrow state
    (map-set escrows escrow-id (merge escrow { state: STATE-FUNDED }))
    (ok true)
  )
)

;; Complete escrow (buyer confirms receipt)
(define-public (complete-escrow (escrow-id uint))
  (let (
    (escrow (unwrap! (map-get? escrows escrow-id) ERR-NOT-FOUND))
    (platform-fee-amount (/ (* (get amount escrow) (var-get platform-fee)) BASIS-POINTS))
    (seller-amount (- (get amount escrow) platform-fee-amount))
  )
    (asserts! (is-eq tx-sender (get buyer escrow)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get state escrow) STATE-FUNDED) ERR-INVALID-STATE)
    
    ;; Transfer funds to seller
    (map-set user-balances (get seller escrow) 
             (+ (get-balance (get seller escrow)) seller-amount))
    
    ;; Transfer platform fee to owner
    (map-set user-balances (var-get contract-owner)
             (+ (get-balance (var-get contract-owner)) platform-fee-amount))
    
    ;; Update escrow state
    (map-set escrows escrow-id (merge escrow { state: STATE-COMPLETED }))
    
    ;; Update reputation
    (update-reputation (get buyer escrow) (get amount escrow) false)
    (update-reputation (get seller escrow) (get amount escrow) false)
    
    (ok true)
  )
)

;; Dispute escrow
(define-public (dispute-escrow (escrow-id uint) (reason (string-ascii 300)))
  (let (
    (escrow (unwrap! (map-get? escrows escrow-id) ERR-NOT-FOUND))
  )
    (asserts! (or (is-eq tx-sender (get buyer escrow)) 
                  (is-eq tx-sender (get seller escrow))) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get state escrow) STATE-FUNDED) ERR-INVALID-STATE)
    (asserts! (is-valid-dispute-reason reason) ERR-INVALID-INPUT)
    
    ;; Update escrow with dispute
    (map-set escrows escrow-id (merge escrow { 
      state: STATE-DISPUTED,
      dispute-reason: (some reason)
    }))
    (ok true)
  )
)

;; Resolve dispute (arbiter decision)
(define-public (resolve-dispute (escrow-id uint) (buyer-wins bool))
  (let (
    (escrow (unwrap! (map-get? escrows escrow-id) ERR-NOT-FOUND))
    (amount (get amount escrow))
  )
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get state escrow) STATE-DISPUTED) ERR-INVALID-STATE)
    
    (if buyer-wins
      ;; Refund to buyer
      (map-set user-balances (get buyer escrow)
               (+ (get-balance (get buyer escrow)) amount))
      ;; Pay seller
      (map-set user-balances (get seller escrow)
               (+ (get-balance (get seller escrow)) amount))
    )
    
    ;; Update escrow
    (map-set escrows escrow-id (merge escrow { 
      state: STATE-COMPLETED,
      arbiter-decision: (some buyer-wins)
    }))
    
    ;; Update reputation (disputed deals)
    (update-reputation (get buyer escrow) amount true)
    (update-reputation (get seller escrow) amount true)
    
    (ok true)
  )
)

;; Cancel escrow (before funding or after expiry)
(define-public (cancel-escrow (escrow-id uint))
  (let (
    (escrow (unwrap! (map-get? escrows escrow-id) ERR-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get buyer escrow)) ERR-UNAUTHORIZED)
    (asserts! (or (is-eq (get state escrow) STATE-CREATED)
                  (and (is-eq (get state escrow) STATE-FUNDED)
                       (> block-height (get expires-at escrow)))) ERR-INVALID-STATE)
    
    ;; Refund if funded and expired
    (if (is-eq (get state escrow) STATE-FUNDED)
      (map-set user-balances tx-sender 
               (+ (get-balance tx-sender) (get amount escrow)))
      true
    )
    
    ;; Update state
    (map-set escrows escrow-id (merge escrow { state: STATE-CANCELLED }))
    (ok true)
  )
)

;; Update user reputation
(define-private (update-reputation (user principal) (amount uint) (disputed bool))
  (let (
    (current-rep (default-to { completed-deals: u0, disputed-deals: u0, total-volume: u0 }
                             (map-get? user-reputation user)))
  )
    (map-set user-reputation user {
      completed-deals: (+ (get completed-deals current-rep) u1),
      disputed-deals: (if disputed 
                        (+ (get disputed-deals current-rep) u1)
                        (get disputed-deals current-rep)),
      total-volume: (+ (get total-volume current-rep) amount)
    })
  )
)

;; Read-only functions
(define-read-only (get-escrow (escrow-id uint))
  (map-get? escrows escrow-id)
)

(define-read-only (get-user-reputation (user principal))
  (map-get? user-reputation user)
)

(define-read-only (get-escrow-count)
  (var-get escrow-counter)
)

;; Admin functions
(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
    (asserts! (<= new-fee u1000) ERR-INVALID-INPUT) ;; Max 10%
    (var-set platform-fee new-fee)
    (ok true)
  )
)

(define-public (set-dispute-window (new-window uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
    (asserts! (<= new-window MAX-DISPUTE-WINDOW) ERR-INVALID-INPUT)
    (var-set dispute-window new-window)
    (ok true)
  )
)
