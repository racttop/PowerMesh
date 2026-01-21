;; title: PowerMesh
;; version: 1.0.0
;; summary: Electrical infrastructure modernization protocol
;; description: Creates synthetic exposure to transmission system upgrades,
;;              battery storage deployment, and renewable integration capacity expansion

;; ========================================
;; TRAITS
;; ========================================

;; ========================================
;; TOKEN DEFINITIONS
;; ========================================

;; PowerMesh Token (PMT) - Fungible token representing protocol shares
(define-fungible-token power-mesh-token)

;; Infrastructure NFT - Represents ownership in specific infrastructure projects
(define-non-fungible-token infrastructure-asset uint)

;; ========================================
;; CONSTANTS
;; ========================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-AMOUNT (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-PROJECT-NOT-FOUND (err u103))
(define-constant ERR-PROJECT-INACTIVE (err u104))
(define-constant ERR-INVALID-PROJECT-TYPE (err u105))
(define-constant ERR-ALREADY-EXISTS (err u106))
(define-constant ERR-CAPACITY-EXCEEDED (err u107))
(define-constant ERR-INVALID-STATE (err u108))
(define-constant ERR-ZERO-VALUE (err u109))

;; Project type constants
(define-constant PROJECT-TYPE-TRANSMISSION u1)
(define-constant PROJECT-TYPE-BATTERY u2)
(define-constant PROJECT-TYPE-RENEWABLE u3)

;; Protocol parameters
(define-constant PROTOCOL-FEE-BASIS-POINTS u50) ;; 0.5% fee
(define-constant MAX-ALLOCATION-PERCENT u10000) ;; 100% in basis points
(define-constant YIELD-PRECISION u1000000) ;; 6 decimal precision for yield calculations

;; ========================================
;; DATA VARIABLES
;; ========================================

;; Contract administrator
(define-data-var contract-admin principal tx-sender)

;; Protocol state
(define-data-var protocol-paused bool false)
(define-data-var total-value-locked uint u0)
(define-data-var next-project-id uint u1)
(define-data-var next-asset-id uint u1)
(define-data-var total-fees-collected uint u0)

;; Allocation targets (basis points, must sum to 10000)
(define-data-var transmission-allocation uint u4000) ;; 40%
(define-data-var battery-allocation uint u3000)      ;; 30%
(define-data-var renewable-allocation uint u3000)    ;; 30%

;; ========================================
;; DATA MAPS
;; ========================================

;; Infrastructure project registry
(define-map projects
    uint
    {
        name: (string-ascii 64),
        project-type: uint,
        total-capacity: uint,
        utilized-capacity: uint,
        annual-yield-rate: uint,  ;; In basis points (e.g., 500 = 5%)
        is-active: bool,
        created-at: uint,
        last-updated: uint
    }
)

;; User positions in the protocol
(define-map user-positions
    principal
    {
        total-deposited: uint,
        transmission-exposure: uint,
        battery-exposure: uint,
        renewable-exposure: uint,
        last-claim-height: uint,
        accumulated-yield: uint
    }
)

;; User allocations to specific projects
(define-map user-project-allocations
    { user: principal, project-id: uint }
    uint
)

;; Infrastructure asset metadata
(define-map asset-metadata
    uint
    {
        project-id: uint,
        owner: principal,
        capacity-share: uint,
        minted-at: uint
    }
)

;; Authorized operators (for protocol management)
(define-map authorized-operators principal bool)

;; ========================================
;; PRIVATE FUNCTIONS
;; ========================================

;; Check if caller is admin
(define-private (is-admin)
    (is-eq tx-sender (var-get contract-admin))
)

;; Check if caller is authorized operator
(define-private (is-authorized)
    (or (is-admin) (default-to false (map-get? authorized-operators tx-sender)))
)

;; Calculate protocol fee
(define-private (calculate-fee (amount uint))
    (/ (* amount PROTOCOL-FEE-BASIS-POINTS) u10000)
)

;; Calculate yield for a position with explicit current height
(define-private (calculate-yield-at-height (position {
        total-deposited: uint,
        transmission-exposure: uint,
        battery-exposure: uint,
        renewable-exposure: uint,
        last-claim-height: uint,
        accumulated-yield: uint
    }) (current-height uint))
    (let (
        (blocks-elapsed (- current-height (get last-claim-height position)))
        (base-yield (/ (* (get total-deposited position) blocks-elapsed) u52560)) ;; ~1 year in blocks
    )
        base-yield
    )
)

;; Validate project type
(define-private (is-valid-project-type (project-type uint))
    (or
        (is-eq project-type PROJECT-TYPE-TRANSMISSION)
        (or
            (is-eq project-type PROJECT-TYPE-BATTERY)
            (is-eq project-type PROJECT-TYPE-RENEWABLE)
        )
    )
)

;; ========================================
;; PUBLIC FUNCTIONS
;; ========================================

;; Initialize user position if not exists
(define-public (initialize-position)
    (let (
        (existing-position (map-get? user-positions tx-sender))
    )
        (if (is-some existing-position)
            ERR-ALREADY-EXISTS
            (begin
                (map-set user-positions tx-sender {
                    total-deposited: u0,
                    transmission-exposure: u0,
                    battery-exposure: u0,
                    renewable-exposure: u0,
                    last-claim-height: stacks-block-height,
                    accumulated-yield: u0
                })
                (ok true)
            )
        )
    )
)

;; Deposit STX and receive synthetic exposure
(define-public (deposit (amount uint))
    (let (
        (fee (calculate-fee amount))
        (net-amount (- amount fee))
        (transmission-share (/ (* net-amount (var-get transmission-allocation)) u10000))
        (battery-share (/ (* net-amount (var-get battery-allocation)) u10000))
        (renewable-share (/ (* net-amount (var-get renewable-allocation)) u10000))
        (current-position (default-to {
            total-deposited: u0,
            transmission-exposure: u0,
            battery-exposure: u0,
            renewable-exposure: u0,
            last-claim-height: stacks-block-height,
            accumulated-yield: u0
        } (map-get? user-positions tx-sender)))
    )
        ;; Validations
        (asserts! (not (var-get protocol-paused)) ERR-INVALID-STATE)
        (asserts! (> amount u0) ERR-ZERO-VALUE)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Update protocol state
        (var-set total-value-locked (+ (var-get total-value-locked) net-amount))
        (var-set total-fees-collected (+ (var-get total-fees-collected) fee))

        ;; Mint PMT tokens to user (1:1 with net deposit)
        (try! (ft-mint? power-mesh-token net-amount tx-sender))

        ;; Update user position
        (map-set user-positions tx-sender {
            total-deposited: (+ (get total-deposited current-position) net-amount),
            transmission-exposure: (+ (get transmission-exposure current-position) transmission-share),
            battery-exposure: (+ (get battery-exposure current-position) battery-share),
            renewable-exposure: (+ (get renewable-exposure current-position) renewable-share),
            last-claim-height: stacks-block-height,
            accumulated-yield: (+ (get accumulated-yield current-position) (calculate-yield-at-height current-position stacks-block-height))
        })

        (ok net-amount)
    )
)

;; Withdraw from protocol
(define-public (withdraw (amount uint))
    (let (
        (current-position (unwrap! (map-get? user-positions tx-sender) ERR-INSUFFICIENT-BALANCE))
        (total-deposited (get total-deposited current-position))
    )
        ;; Validations
        (asserts! (not (var-get protocol-paused)) ERR-INVALID-STATE)
        (asserts! (> amount u0) ERR-ZERO-VALUE)
        (asserts! (<= amount total-deposited) ERR-INSUFFICIENT-BALANCE)

        ;; Calculate proportional exposure reduction
        (let (
            (ratio (/ (* amount YIELD-PRECISION) total-deposited))
            (transmission-reduction (/ (* (get transmission-exposure current-position) ratio) YIELD-PRECISION))
            (battery-reduction (/ (* (get battery-exposure current-position) ratio) YIELD-PRECISION))
            (renewable-reduction (/ (* (get renewable-exposure current-position) ratio) YIELD-PRECISION))
        )
            ;; Burn PMT tokens
            (try! (ft-burn? power-mesh-token amount tx-sender))

            ;; Transfer STX back to user
            (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))

            ;; Update protocol state
            (var-set total-value-locked (- (var-get total-value-locked) amount))

            ;; Update user position
            (map-set user-positions tx-sender {
                total-deposited: (- total-deposited amount),
                transmission-exposure: (- (get transmission-exposure current-position) transmission-reduction),
                battery-exposure: (- (get battery-exposure current-position) battery-reduction),
                renewable-exposure: (- (get renewable-exposure current-position) renewable-reduction),
                last-claim-height: stacks-block-height,
                accumulated-yield: (+ (get accumulated-yield current-position) (calculate-yield-at-height current-position stacks-block-height))
            })

            (ok amount)
        )
    )
)

;; Claim accumulated yield
(define-public (claim-yield)
    (let (
        (current-position (unwrap! (map-get? user-positions tx-sender) ERR-INSUFFICIENT-BALANCE))
        (pending-yield (calculate-yield-at-height current-position stacks-block-height))
        (total-yield (+ pending-yield (get accumulated-yield current-position)))
    )
        (asserts! (> total-yield u0) ERR-ZERO-VALUE)

        ;; Mint yield as PMT tokens
        (try! (ft-mint? power-mesh-token total-yield tx-sender))

        ;; Reset yield tracking
        (map-set user-positions tx-sender (merge current-position {
            last-claim-height: stacks-block-height,
            accumulated-yield: u0
        }))

        (ok total-yield)
    )
)

;; Register new infrastructure project (admin only)
(define-public (register-project
    (name (string-ascii 64))
    (project-type uint)
    (total-capacity uint)
    (annual-yield-rate uint)
)
    (let (
        (project-id (var-get next-project-id))
    )
        ;; Validations
        (asserts! (is-authorized) ERR-NOT-AUTHORIZED)
        (asserts! (is-valid-project-type project-type) ERR-INVALID-PROJECT-TYPE)
        (asserts! (> total-capacity u0) ERR-ZERO-VALUE)

        ;; Create project
        (map-set projects project-id {
            name: name,
            project-type: project-type,
            total-capacity: total-capacity,
            utilized-capacity: u0,
            annual-yield-rate: annual-yield-rate,
            is-active: true,
            created-at: stacks-block-height,
            last-updated: stacks-block-height
        })

        ;; Increment project counter
        (var-set next-project-id (+ project-id u1))

        (ok project-id)
    )
)

;; Allocate position to specific project
(define-public (allocate-to-project (project-id uint) (amount uint))
    (let (
        (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
        (current-position (unwrap! (map-get? user-positions tx-sender) ERR-INSUFFICIENT-BALANCE))
        (current-allocation (default-to u0 (map-get? user-project-allocations { user: tx-sender, project-id: project-id })))
        (available-capacity (- (get total-capacity project) (get utilized-capacity project)))
    )
        ;; Validations
        (asserts! (get is-active project) ERR-PROJECT-INACTIVE)
        (asserts! (> amount u0) ERR-ZERO-VALUE)
        (asserts! (<= amount available-capacity) ERR-CAPACITY-EXCEEDED)
        (asserts! (<= amount (get total-deposited current-position)) ERR-INSUFFICIENT-BALANCE)

        ;; Update project capacity
        (map-set projects project-id (merge project {
            utilized-capacity: (+ (get utilized-capacity project) amount),
            last-updated: stacks-block-height
        }))

        ;; Update user allocation
        (map-set user-project-allocations
            { user: tx-sender, project-id: project-id }
            (+ current-allocation amount)
        )

        (ok true)
    )
)

;; Mint infrastructure asset NFT
(define-public (mint-infrastructure-asset (project-id uint) (capacity-share uint))
    (let (
        (asset-id (var-get next-asset-id))
        (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
        (user-allocation (default-to u0 (map-get? user-project-allocations { user: tx-sender, project-id: project-id })))
    )
        ;; Validations
        (asserts! (get is-active project) ERR-PROJECT-INACTIVE)
        (asserts! (>= user-allocation capacity-share) ERR-INSUFFICIENT-BALANCE)

        ;; Mint NFT
        (try! (nft-mint? infrastructure-asset asset-id tx-sender))

        ;; Store metadata
        (map-set asset-metadata asset-id {
            project-id: project-id,
            owner: tx-sender,
            capacity-share: capacity-share,
            minted-at: stacks-block-height
        })

        ;; Reduce user allocation (converted to NFT)
        (map-set user-project-allocations
            { user: tx-sender, project-id: project-id }
            (- user-allocation capacity-share)
        )

        ;; Increment asset counter
        (var-set next-asset-id (+ asset-id u1))

        (ok asset-id)
    )
)

;; Transfer infrastructure asset
(define-public (transfer-asset (asset-id uint) (recipient principal))
    (let (
        (asset (unwrap! (map-get? asset-metadata asset-id) ERR-PROJECT-NOT-FOUND))
    )
        (asserts! (is-eq (get owner asset) tx-sender) ERR-NOT-AUTHORIZED)

        ;; Transfer NFT
        (try! (nft-transfer? infrastructure-asset asset-id tx-sender recipient))

        ;; Update metadata
        (map-set asset-metadata asset-id (merge asset {
            owner: recipient
        }))

        (ok true)
    )
)

;; Transfer PMT tokens
(define-public (transfer-tokens (amount uint) (recipient principal))
    (begin
        (asserts! (> amount u0) ERR-ZERO-VALUE)
        (try! (ft-transfer? power-mesh-token amount tx-sender recipient))
        (ok true)
    )
)

;; ========================================
;; ADMIN FUNCTIONS
;; ========================================

;; Update allocation percentages
(define-public (update-allocations
    (transmission uint)
    (battery uint)
    (renewable uint)
)
    (begin
        (asserts! (is-admin) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (+ transmission (+ battery renewable)) u10000) ERR-INVALID-AMOUNT)

        (var-set transmission-allocation transmission)
        (var-set battery-allocation battery)
        (var-set renewable-allocation renewable)

        (ok true)
    )
)

;; Toggle project active status
(define-public (toggle-project-status (project-id uint))
    (let (
        (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
    )
        (asserts! (is-authorized) ERR-NOT-AUTHORIZED)

        (map-set projects project-id (merge project {
            is-active: (not (get is-active project)),
            last-updated: stacks-block-height
        }))

        (ok true)
    )
)

;; Add authorized operator
(define-public (add-operator (operator principal))
    (begin
        (asserts! (is-admin) ERR-NOT-AUTHORIZED)
        (map-set authorized-operators operator true)
        (ok true)
    )
)

;; Remove authorized operator
(define-public (remove-operator (operator principal))
    (begin
        (asserts! (is-admin) ERR-NOT-AUTHORIZED)
        (map-delete authorized-operators operator)
        (ok true)
    )
)

;; Pause/unpause protocol
(define-public (set-protocol-paused (paused bool))
    (begin
        (asserts! (is-admin) ERR-NOT-AUTHORIZED)
        (var-set protocol-paused paused)
        (ok true)
    )
)

;; Transfer admin role
(define-public (transfer-admin (new-admin principal))
    (begin
        (asserts! (is-admin) ERR-NOT-AUTHORIZED)
        (var-set contract-admin new-admin)
        (ok true)
    )
)

;; Withdraw protocol fees (admin only)
(define-public (withdraw-fees (amount uint))
    (begin
        (asserts! (is-admin) ERR-NOT-AUTHORIZED)
        (asserts! (<= amount (var-get total-fees-collected)) ERR-INSUFFICIENT-BALANCE)

        (try! (as-contract (stx-transfer? amount tx-sender (var-get contract-admin))))
        (var-set total-fees-collected (- (var-get total-fees-collected) amount))

        (ok amount)
    )
)

;; ========================================
;; READ-ONLY FUNCTIONS
;; ========================================

;; Get protocol statistics
(define-read-only (get-protocol-stats)
    {
        total-value-locked: (var-get total-value-locked),
        total-fees-collected: (var-get total-fees-collected),
        total-projects: (- (var-get next-project-id) u1),
        total-assets-minted: (- (var-get next-asset-id) u1),
        is-paused: (var-get protocol-paused),
        transmission-allocation: (var-get transmission-allocation),
        battery-allocation: (var-get battery-allocation),
        renewable-allocation: (var-get renewable-allocation)
    }
)

;; Get user position
(define-read-only (get-user-position (user principal))
    (map-get? user-positions user)
)

;; Get user pending yield
(define-read-only (get-pending-yield (user principal))
    (match (map-get? user-positions user)
        position (ok (+ (calculate-yield-at-height position stacks-block-height) (get accumulated-yield position)))
        ERR-INSUFFICIENT-BALANCE
    )
)

;; Get project details
(define-read-only (get-project (project-id uint))
    (map-get? projects project-id)
)

;; Get user allocation to project
(define-read-only (get-user-project-allocation (user principal) (project-id uint))
    (default-to u0 (map-get? user-project-allocations { user: tx-sender, project-id: project-id }))
)

;; Get infrastructure asset metadata
(define-read-only (get-asset-metadata (asset-id uint))
    (map-get? asset-metadata asset-id)
)

;; Get PMT token balance
(define-read-only (get-token-balance (user principal))
    (ft-get-balance power-mesh-token user)
)

;; Get total PMT supply
(define-read-only (get-total-supply)
    (ft-get-supply power-mesh-token)
)

;; Check if user is operator
(define-read-only (is-operator (user principal))
    (default-to false (map-get? authorized-operators user))
)

;; Get contract admin
(define-read-only (get-admin)
    (var-get contract-admin)
)

;; Get project type name
(define-read-only (get-project-type-name (project-type uint))
    (if (is-eq project-type PROJECT-TYPE-TRANSMISSION)
        (ok "Transmission System Upgrade")
        (if (is-eq project-type PROJECT-TYPE-BATTERY)
            (ok "Battery Storage Deployment")
            (if (is-eq project-type PROJECT-TYPE-RENEWABLE)
                (ok "Renewable Integration Capacity")
                ERR-INVALID-PROJECT-TYPE
            )
        )
    )
)
