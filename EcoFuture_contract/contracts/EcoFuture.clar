;; title: EcoFuture
;; version: 1.0.0
;; summary: Synthetic carbon credit futures and forward contracts for DeFi derivatives
;; description: This contract enables creation, trading, and settlement of synthetic carbon credit
;; futures and forward contracts for price discovery and risk management in carbon markets.

;; traits
;;

;; token definitions
;;

;; constants
;;

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-CONTRACT-NOT-FOUND (err u101))
(define-constant ERR-CONTRACT-EXPIRED (err u102))
(define-constant ERR-CONTRACT-NOT-EXPIRED (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-INVALID-PRICE (err u105))
(define-constant ERR-INVALID-MATURITY (err u106))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u107))
(define-constant ERR-ALREADY-SETTLED (err u108))
(define-constant ERR-POSITION-NOT-FOUND (err u109))
(define-constant ERR-INVALID-POSITION-TYPE (err u110))
(define-constant ERR-CONTRACT-PAUSED (err u111))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-COLLATERAL-RATIO u150) ;; 150% collateralization
(define-constant BASIS-POINTS u10000)

;; data vars
;;

(define-data-var contract-nonce uint u0)
(define-data-var oracle-price uint u0) ;; Price in micro-units (1/1000000)
(define-data-var contract-paused bool false)

;; data maps
;;

;; Contract definition: stores futures/forward contract details
(define-map contracts
    uint ;; contract-id
    {
        contract-type: (string-ascii 10), ;; "FUTURE" or "FORWARD"
        underlying-asset: (string-ascii 20), ;; e.g., "CARBON-CREDIT"
        strike-price: uint, ;; Price in micro-units
        contract-size: uint, ;; Amount of underlying asset
        maturity-height: uint, ;; Block height when contract expires
        created-at: uint,
        creator: principal,
        is-settled: bool,
        settlement-price: uint
    }
)

;; Position tracking: tracks long/short positions for each participant
(define-map positions
    {contract-id: uint, holder: principal}
    {
        position-type: (string-ascii 10), ;; "LONG" or "SHORT"
        quantity: uint,
        entry-price: uint,
        collateral: uint,
        realized-pnl: int ;; Profit and loss
    }
)

;; Collateral balances
(define-map collateral-balances
    principal
    uint
)

;; Market statistics
(define-map contract-open-interest
    uint ;; contract-id
    {
        total-long: uint,
        total-short: uint,
        last-traded-price: uint
    }
)

;; public functions
;;

;; Deposit collateral to participate in derivatives trading
(define-public (deposit-collateral (amount uint))
    (let
        (
            (current-balance (default-to u0 (map-get? collateral-balances tx-sender)))
        )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        ;; In production, this would transfer actual tokens (e.g., STX or stablecoins)
        ;; For this implementation, we track balances internally
        (map-set collateral-balances tx-sender (+ current-balance amount))
        (ok amount)
    )
)

;; Withdraw collateral (only if not locked in positions)
(define-public (withdraw-collateral (amount uint))
    (let
        (
            (current-balance (default-to u0 (map-get? collateral-balances tx-sender)))
        )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= current-balance amount) ERR-INSUFFICIENT-COLLATERAL)
        ;; In production, check if collateral is locked in active positions
        (map-set collateral-balances tx-sender (- current-balance amount))
        (ok amount)
    )
)

;; Create a new futures or forward contract
(define-public (create-contract
    (contract-type (string-ascii 10))
    (underlying-asset (string-ascii 20))
    (strike-price uint)
    (contract-size uint)
    (maturity-blocks uint))
    (let
        (
            (contract-id (+ (var-get contract-nonce) u1))
            (maturity-height (+ stacks-block-height maturity-blocks))
        )
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (> strike-price u0) ERR-INVALID-PRICE)
        (asserts! (> contract-size u0) ERR-INVALID-AMOUNT)
        (asserts! (> maturity-blocks u0) ERR-INVALID-MATURITY)

        (map-set contracts contract-id {
            contract-type: contract-type,
            underlying-asset: underlying-asset,
            strike-price: strike-price,
            contract-size: contract-size,
            maturity-height: maturity-height,
            created-at: stacks-block-height,
            creator: tx-sender,
            is-settled: false,
            settlement-price: u0
        })

        (map-set contract-open-interest contract-id {
            total-long: u0,
            total-short: u0,
            last-traded-price: strike-price
        })

        (var-set contract-nonce contract-id)
        (ok contract-id)
    )
)

;; Open a position (long or short)
(define-public (open-position
    (contract-id uint)
    (position-type (string-ascii 10))
    (quantity uint)
    (price uint))
    (let
        (
            (contract-data (unwrap! (map-get? contracts contract-id) ERR-CONTRACT-NOT-FOUND))
            (collateral-balance (default-to u0 (map-get? collateral-balances tx-sender)))
            (required-collateral (/ (* price quantity MIN-COLLATERAL-RATIO) BASIS-POINTS))
            (existing-position (map-get? positions {contract-id: contract-id, holder: tx-sender}))
            (oi-data (unwrap! (map-get? contract-open-interest contract-id) ERR-CONTRACT-NOT-FOUND))
        )
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (not (get is-settled contract-data)) ERR-ALREADY-SETTLED)
        (asserts! (< stacks-block-height (get maturity-height contract-data)) ERR-CONTRACT-EXPIRED)
        (asserts! (> quantity u0) ERR-INVALID-AMOUNT)
        (asserts! (>= collateral-balance required-collateral) ERR-INSUFFICIENT-COLLATERAL)

        ;; Update or create position
        (match existing-position
            position
            ;; Update existing position
            (map-set positions {contract-id: contract-id, holder: tx-sender}
                (merge position {
                    quantity: (+ (get quantity position) quantity),
                    collateral: (+ (get collateral position) required-collateral)
                })
            )
            ;; Create new position
            (map-set positions {contract-id: contract-id, holder: tx-sender} {
                position-type: position-type,
                quantity: quantity,
                entry-price: price,
                collateral: required-collateral,
                realized-pnl: 0
            })
        )

        ;; Update open interest
        (map-set contract-open-interest contract-id
            (if (is-eq position-type "LONG")
                {
                    total-long: (+ (get total-long oi-data) quantity),
                    total-short: (get total-short oi-data),
                    last-traded-price: price
                }
                {
                    total-long: (get total-long oi-data),
                    total-short: (+ (get total-short oi-data) quantity),
                    last-traded-price: price
                }
            )
        )

        ;; Lock collateral
        (map-set collateral-balances tx-sender (- collateral-balance required-collateral))

        (ok true)
    )
)

;; Close a position
(define-public (close-position (contract-id uint) (quantity uint))
    (let
        (
            (position-data (unwrap! (map-get? positions {contract-id: contract-id, holder: tx-sender}) ERR-POSITION-NOT-FOUND))
            (contract-data (unwrap! (map-get? contracts contract-id) ERR-CONTRACT-NOT-FOUND))
            (current-price (var-get oracle-price))
            (position-quantity (get quantity position-data))
            (entry-price (get entry-price position-data))
            (position-type (get position-type position-data))
            (pnl (calculate-pnl position-type entry-price current-price quantity))
            (collateral-to-release (/ (* (get collateral position-data) quantity) position-quantity))
            (current-balance (default-to u0 (map-get? collateral-balances tx-sender)))
        )
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (<= quantity position-quantity) ERR-INVALID-AMOUNT)

        ;; Update position
        (if (is-eq quantity position-quantity)
            ;; Close entire position
            (map-delete positions {contract-id: contract-id, holder: tx-sender})
            ;; Partial close
            (map-set positions {contract-id: contract-id, holder: tx-sender}
                (merge position-data {
                    quantity: (- position-quantity quantity),
                    collateral: (- (get collateral position-data) collateral-to-release),
                    realized-pnl: (+ (get realized-pnl position-data) pnl)
                })
            )
        )

        ;; Release collateral plus PnL
        (let ((final-balance (if (>= pnl 0)
                (+ current-balance collateral-to-release (to-uint pnl))
                (- (+ current-balance collateral-to-release) (to-uint (* pnl -1))))))
            (map-set collateral-balances tx-sender final-balance)
        )

        (ok pnl)
    )
)

;; Settle contract at maturity (can be called by anyone after maturity)
(define-public (settle-contract (contract-id uint) (settlement-price uint))
    (let
        (
            (contract-data (unwrap! (map-get? contracts contract-id) ERR-CONTRACT-NOT-FOUND))
        )
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (>= stacks-block-height (get maturity-height contract-data)) ERR-CONTRACT-NOT-EXPIRED)
        (asserts! (not (get is-settled contract-data)) ERR-ALREADY-SETTLED)
        (asserts! (> settlement-price u0) ERR-INVALID-PRICE)

        (map-set contracts contract-id
            (merge contract-data {
                is-settled: true,
                settlement-price: settlement-price
            })
        )

        ;; Update oracle price
        (var-set oracle-price settlement-price)

        (ok true)
    )
)

;; Admin function to update oracle price
(define-public (update-oracle-price (new-price uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (> new-price u0) ERR-INVALID-PRICE)
        (var-set oracle-price new-price)
        (ok new-price)
    )
)

;; Admin function to pause/unpause contract
(define-public (set-contract-pause (paused bool))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set contract-paused paused)
        (ok paused)
    )
)

;; read only functions
;;

;; Get contract details
(define-read-only (get-contract (contract-id uint))
    (map-get? contracts contract-id)
)

;; Get position details
(define-read-only (get-position (contract-id uint) (holder principal))
    (map-get? positions {contract-id: contract-id, holder: holder})
)

;; Get collateral balance
(define-read-only (get-collateral-balance (account principal))
    (ok (default-to u0 (map-get? collateral-balances account)))
)

;; Get open interest for a contract
(define-read-only (get-open-interest (contract-id uint))
    (map-get? contract-open-interest contract-id)
)

;; Get current oracle price
(define-read-only (get-oracle-price)
    (ok (var-get oracle-price))
)

;; Get contract nonce (total contracts created)
(define-read-only (get-contract-nonce)
    (ok (var-get contract-nonce))
)

;; Check if contract is expired
(define-read-only (is-contract-expired (contract-id uint))
    (match (map-get? contracts contract-id)
        contract-data (ok (>= stacks-block-height (get maturity-height contract-data)))
        ERR-CONTRACT-NOT-FOUND
    )
)

;; Get contract status
(define-read-only (get-contract-status (contract-id uint))
    (match (map-get? contracts contract-id)
        contract-data
        (ok {
            is-expired: (>= stacks-block-height (get maturity-height contract-data)),
            is-settled: (get is-settled contract-data),
            blocks-until-maturity: (if (>= stacks-block-height (get maturity-height contract-data))
                u0
                (- (get maturity-height contract-data) stacks-block-height))
        })
        ERR-CONTRACT-NOT-FOUND
    )
)

;; Calculate unrealized PnL for a position
(define-read-only (calculate-unrealized-pnl (contract-id uint) (holder principal))
    (let
        (
            (position-data (unwrap! (map-get? positions {contract-id: contract-id, holder: holder}) ERR-POSITION-NOT-FOUND))
            (current-price (var-get oracle-price))
            (entry-price (get entry-price position-data))
            (quantity (get quantity position-data))
            (position-type (get position-type position-data))
        )
        (ok (calculate-pnl position-type entry-price current-price quantity))
    )
)

;; private functions
;;

;; Calculate profit and loss
(define-private (calculate-pnl (position-type (string-ascii 10)) (entry-price uint) (current-price uint) (quantity uint))
    (if (is-eq position-type "LONG")
        ;; Long position: profit when price increases
        (* (to-int (- current-price entry-price)) (to-int quantity))
        ;; Short position: profit when price decreases
        (* (to-int (- entry-price current-price)) (to-int quantity))
    )
)
