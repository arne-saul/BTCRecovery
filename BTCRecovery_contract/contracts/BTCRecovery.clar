
;; BTCRecovery - Cross-chain AMM Liquidity Pool with Bitcoin Wallet Recovery
;; title: BTCRecovery
;; version: 1.0.0
;; summary: A cross-chain AMM liquidity pool with Bitcoin wallet recovery features
;; description: This contract provides automated market maker functionality for STX/BTC pairs
;;              with integrated Bitcoin wallet recovery mechanisms for enhanced security

;; traits
;;

;; token definitions
;;

;; constants
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-INSUFFICIENT-BALANCE (err u402))
(define-constant ERR-INSUFFICIENT-LIQUIDITY (err u403))
(define-constant ERR-INVALID-AMOUNT (err u404))
(define-constant ERR-SLIPPAGE-TOO-HIGH (err u405))
(define-constant ERR-WALLET-NOT-FOUND (err u406))
(define-constant ERR-RECOVERY-EXPIRED (err u407))
(define-constant ERR-INVALID-SIGNATURE (err u408))
(define-constant ERR-POOL-NOT-INITIALIZED (err u409))
(define-constant ERR-ZERO-AMOUNT (err u410))

(define-constant CONTRACT-OWNER tx-sender)
(define-constant RECOVERY-TIMEOUT u144) ;; ~24 hours in blocks
(define-constant MIN-LIQUIDITY u1000)
(define-constant FEE-RATE u30) ;; 0.3% fee rate (30/10000)

;; data vars
(define-data-var pool-stx-balance uint u0)
(define-data-var pool-btc-balance uint u0)
(define-data-var total-lp-tokens uint u0)
(define-data-var pool-initialized bool false)

;; data maps
;; Liquidity provider balances
(define-map lp-balances principal uint)

;; Bitcoin wallet recovery data
(define-map wallet-recovery
  { btc-address: (string-ascii 64) }
  {
    owner: principal,
    recovery-key: (buff 33),
    expiry-block: uint,
    verified: bool
  }
)

;; Recovery requests
(define-map recovery-requests
  { request-id: uint }
  {
    btc-address: (string-ascii 64),
    requester: principal,
    created-at: uint,
    status: (string-ascii 20)
  }
)

(define-data-var next-recovery-id uint u1)

;; AMM swap history for analytics
(define-map swap-history
  { tx-id: uint }
  {
    user: principal,
    stx-amount: uint,
    btc-amount: uint,
    swap-type: (string-ascii 10),
    block-height: uint
  }
)

(define-data-var next-swap-id uint u1)

;; public functions

;; Initialize the liquidity pool
(define-public (initialize-pool (initial-stx uint) (initial-btc uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (not (var-get pool-initialized)) ERR-POOL-NOT-INITIALIZED)
    (asserts! (> initial-stx u0) ERR-ZERO-AMOUNT)
    (asserts! (> initial-btc u0) ERR-ZERO-AMOUNT)

    (var-set pool-stx-balance initial-stx)
    (var-set pool-btc-balance initial-btc)
    (var-set total-lp-tokens (sqrt (* initial-stx initial-btc)))
    (var-set pool-initialized true)

    (map-set lp-balances CONTRACT-OWNER (var-get total-lp-tokens))

    (ok true)
  )
)

;; Add liquidity to the pool
(define-public (add-liquidity (stx-amount uint) (btc-amount uint) (min-lp-tokens uint))
  (let (
    (current-stx (var-get pool-stx-balance))
    (current-btc (var-get pool-btc-balance))
    (current-lp-supply (var-get total-lp-tokens))
    (lp-tokens-to-mint
      (if (is-eq current-lp-supply u0)
        (sqrt (* stx-amount btc-amount))
        (min
          (/ (* stx-amount current-lp-supply) current-stx)
          (/ (* btc-amount current-lp-supply) current-btc)
        )
      )
    )
  )
    (asserts! (var-get pool-initialized) ERR-POOL-NOT-INITIALIZED)
    (asserts! (> stx-amount u0) ERR-ZERO-AMOUNT)
    (asserts! (> btc-amount u0) ERR-ZERO-AMOUNT)
    (asserts! (>= lp-tokens-to-mint min-lp-tokens) ERR-SLIPPAGE-TOO-HIGH)

    ;; Update pool balances
    (var-set pool-stx-balance (+ current-stx stx-amount))
    (var-set pool-btc-balance (+ current-btc btc-amount))
    (var-set total-lp-tokens (+ current-lp-supply lp-tokens-to-mint))

    ;; Update user LP balance
    (map-set lp-balances tx-sender
      (+ (default-to u0 (map-get? lp-balances tx-sender)) lp-tokens-to-mint))

    (ok lp-tokens-to-mint)
  )
)

;; Remove liquidity from the pool
(define-public (remove-liquidity (lp-tokens uint) (min-stx uint) (min-btc uint))
  (let (
    (user-lp-balance (default-to u0 (map-get? lp-balances tx-sender)))
    (current-stx (var-get pool-stx-balance))
    (current-btc (var-get pool-btc-balance))
    (current-lp-supply (var-get total-lp-tokens))
    (stx-to-return (/ (* lp-tokens current-stx) current-lp-supply))
    (btc-to-return (/ (* lp-tokens current-btc) current-lp-supply))
  )
    (asserts! (> lp-tokens u0) ERR-ZERO-AMOUNT)
    (asserts! (>= user-lp-balance lp-tokens) ERR-INSUFFICIENT-BALANCE)
    (asserts! (>= stx-to-return min-stx) ERR-SLIPPAGE-TOO-HIGH)
    (asserts! (>= btc-to-return min-btc) ERR-SLIPPAGE-TOO-HIGH)

    ;; Update pool balances
    (var-set pool-stx-balance (- current-stx stx-to-return))
    (var-set pool-btc-balance (- current-btc btc-to-return))
    (var-set total-lp-tokens (- current-lp-supply lp-tokens))

    ;; Update user LP balance
    (map-set lp-balances tx-sender (- user-lp-balance lp-tokens))

    (ok { stx-amount: stx-to-return, btc-amount: btc-to-return })
  )
)

;; Swap STX for BTC
(define-public (swap-stx-for-btc (stx-amount uint) (min-btc-out uint))
  (let (
    (current-stx (var-get pool-stx-balance))
    (current-btc (var-get pool-btc-balance))
    (stx-after-fee (- stx-amount (/ (* stx-amount FEE-RATE) u10000)))
    (btc-out (get-btc-out stx-after-fee current-stx current-btc))
  )
    (asserts! (var-get pool-initialized) ERR-POOL-NOT-INITIALIZED)
    (asserts! (> stx-amount u0) ERR-ZERO-AMOUNT)
    (asserts! (>= btc-out min-btc-out) ERR-SLIPPAGE-TOO-HIGH)
    (asserts! (> current-btc btc-out) ERR-INSUFFICIENT-LIQUIDITY)

    ;; Update pool balances
    (var-set pool-stx-balance (+ current-stx stx-amount))
    (var-set pool-btc-balance (- current-btc btc-out))

    ;; Record swap history
    (map-set swap-history
      { tx-id: (var-get next-swap-id) }
      {
        user: tx-sender,
        stx-amount: stx-amount,
        btc-amount: btc-out,
        swap-type: "STX->BTC",
        block-height: block-height
      }
    )
    (var-set next-swap-id (+ (var-get next-swap-id) u1))

    (ok btc-out)
  )
)

;; Swap BTC for STX
(define-public (swap-btc-for-stx (btc-amount uint) (min-stx-out uint))
  (let (
    (current-stx (var-get pool-stx-balance))
    (current-btc (var-get pool-btc-balance))
    (btc-after-fee (- btc-amount (/ (* btc-amount FEE-RATE) u10000)))
    (stx-out (get-stx-out btc-after-fee current-btc current-stx))
  )
    (asserts! (var-get pool-initialized) ERR-POOL-NOT-INITIALIZED)
    (asserts! (> btc-amount u0) ERR-ZERO-AMOUNT)
    (asserts! (>= stx-out min-stx-out) ERR-SLIPPAGE-TOO-HIGH)
    (asserts! (> current-stx stx-out) ERR-INSUFFICIENT-LIQUIDITY)

    ;; Update pool balances
    (var-set pool-btc-balance (+ current-btc btc-amount))
    (var-set pool-stx-balance (- current-stx stx-out))

    ;; Record swap history
    (map-set swap-history
      { tx-id: (var-get next-swap-id) }
      {
        user: tx-sender,
        stx-amount: stx-out,
        btc-amount: btc-amount,
        swap-type: "BTC->STX",
        block-height: block-height
      }
    )
    (var-set next-swap-id (+ (var-get next-swap-id) u1))

    (ok stx-out)
  )
)

;; Register a Bitcoin wallet for recovery
(define-public (register-wallet-recovery (btc-address (string-ascii 64)) (recovery-key (buff 33)))
  (begin
    (asserts! (> (len btc-address) u0) ERR-INVALID-AMOUNT)
    (asserts! (is-none (map-get? wallet-recovery { btc-address: btc-address })) ERR-WALLET-NOT-FOUND)

    (map-set wallet-recovery
      { btc-address: btc-address }
      {
        owner: tx-sender,
        recovery-key: recovery-key,
        expiry-block: (+ block-height RECOVERY-TIMEOUT),
        verified: false
      }
    )

    (ok true)
  )
)

;; Request wallet recovery
(define-public (request-wallet-recovery (btc-address (string-ascii 64)))
  (let (
    (wallet-info (unwrap! (map-get? wallet-recovery { btc-address: btc-address }) ERR-WALLET-NOT-FOUND))
    (recovery-id (var-get next-recovery-id))
  )
    (asserts! (is-eq (get owner wallet-info) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (> (get expiry-block wallet-info) block-height) ERR-RECOVERY-EXPIRED)

    (map-set recovery-requests
      { request-id: recovery-id }
      {
        btc-address: btc-address,
        requester: tx-sender,
        created-at: block-height,
        status: "pending"
      }
    )

    (var-set next-recovery-id (+ recovery-id u1))

    (ok recovery-id)
  )
)

;; Verify wallet recovery (admin function)
(define-public (verify-wallet-recovery (btc-address (string-ascii 64)) (signature (buff 65)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)

    (match (map-get? wallet-recovery { btc-address: btc-address })
      wallet-info
      (begin
        (map-set wallet-recovery
          { btc-address: btc-address }
          (merge wallet-info { verified: true })
        )
        (ok true)
      )
      ERR-WALLET-NOT-FOUND
    )
  )
)

;; read only functions

;; Get current pool state
(define-read-only (get-pool-info)
  {
    stx-balance: (var-get pool-stx-balance),
    btc-balance: (var-get pool-btc-balance),
    total-lp-tokens: (var-get total-lp-tokens),
    initialized: (var-get pool-initialized)
  }
)

;; Get user LP token balance
(define-read-only (get-lp-balance (user principal))
  (default-to u0 (map-get? lp-balances user))
)

;; Calculate BTC output for STX input (constant product formula)
(define-read-only (get-btc-out (stx-in uint) (stx-reserve uint) (btc-reserve uint))
  (let (
    (numerator (* stx-in btc-reserve))
    (denominator (+ stx-reserve stx-in))
  )
    (if (is-eq denominator u0)
      u0
      (/ numerator denominator)
    )
  )
)

;; Calculate STX output for BTC input (constant product formula)
(define-read-only (get-stx-out (btc-in uint) (btc-reserve uint) (stx-reserve uint))
  (let (
    (numerator (* btc-in stx-reserve))
    (denominator (+ btc-reserve btc-in))
  )
    (if (is-eq denominator u0)
      u0
      (/ numerator denominator)
    )
  )
)

;; Get wallet recovery info
(define-read-only (get-wallet-recovery (btc-address (string-ascii 64)))
  (map-get? wallet-recovery { btc-address: btc-address })
)

;; Get recovery request info
(define-read-only (get-recovery-request (request-id uint))
  (map-get? recovery-requests { request-id: request-id })
)

;; Get swap history
(define-read-only (get-swap-history (tx-id uint))
  (map-get? swap-history { tx-id: tx-id })
)

;; private functions

;; Calculate absolute difference
(define-private (abs-diff (a uint) (b uint))
  (if (>= a b)
    (- a b)
    (- b a)
  )
)

;; Calculate minimum of two values
(define-private (min (a uint) (b uint))
  (if (<= a b) a b)
)

;; Calculate square root using a simple approximation
(define-private (sqrt (n uint))
  (if (<= n u1)
    n
    ;; Simple approximation: use bitwise approach for efficiency
    (if (<= n u4)
      u2
      (if (<= n u9)
        u3
        (if (<= n u16)
          u4
          (if (<= n u25)
            u5
            (if (<= n u36)
              u6
              (if (<= n u49)
                u7
                (if (<= n u64)
                  u8
                  (if (<= n u81)
                    u9
                    (if (<= n u100)
                      u10
                      ;; For larger numbers, use approximation
                      (/ n u10)
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  )
)
