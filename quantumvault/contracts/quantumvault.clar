;; Quantum Vault - A time-locked savings vault with probabilistic rewards
;; Innovative features: Quantum-inspired random rewards, compound interest simulation,
;; emergency withdrawal with penalties, and delegation system

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INSUFFICIENT-BALANCE (err u101))
(define-constant ERR-VAULT-NOT-FOUND (err u102))
(define-constant ERR-VAULT-LOCKED (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-INVALID-DURATION (err u105))
(define-constant ERR-DELEGATION-EXISTS (err u106))
(define-constant ERR-NO-DELEGATION (err u107))
(define-constant ERR-SELF-DELEGATION (err u108))
(define-constant ERR-EXCEEDED-MAX-VAULTS (err u109))

;; Minimum and maximum constraints
(define-constant MIN-DEPOSIT u1000000) ;; 1 STX minimum
(define-constant MAX-DEPOSIT u1000000000000) ;; 1M STX maximum
(define-constant MIN-LOCK-BLOCKS u144) ;; ~1 day minimum
(define-constant MAX-LOCK-BLOCKS u52560) ;; ~365 days maximum
(define-constant MAX-VAULTS-PER-USER u10)
(define-constant EARLY-WITHDRAWAL-PENALTY u20) ;; 20% penalty
(define-constant BASE-REWARD-RATE u5) ;; 5% base APY

;; Data Variables
(define-data-var vault-nonce uint u0)
(define-data-var total-locked uint u0)
(define-data-var total-rewards-paid uint u0)
(define-data-var protocol-fee-accumulated uint u0)
(define-data-var emergency-mode bool false)
(define-data-var reward-pool uint u0)

;; Data Maps
(define-map vaults 
    uint 
    {
        owner: principal,
        amount: uint,
        reward-earned: uint,
        lock-block: uint,
        unlock-block: uint,
        is-active: bool,
        delegated-to: (optional principal),
        bonus-multiplier: uint
    }
)

(define-map user-vault-ids principal (list 10 uint))

(define-map delegation-permissions 
    {owner: principal, delegate: principal} 
    {can-withdraw: bool, expires-at: uint}
)

(define-map user-stats 
    principal 
    {
        total-deposited: uint,
        total-withdrawn: uint,
        total-rewards: uint,
        vault-count: uint
    }
)

;; Private Functions

(define-private (calculate-quantum-bonus (seed uint))
    ;; Quantum-inspired randomness for bonus calculation
    ;; Returns a multiplier between 100-200 (representing 1x to 2x)
    (let 
        (
            (hash-bytes (sha256 (uint-to-buff seed)))
            ;; Take first 16 bytes of the hash for conversion
            (hash-value (buff-to-uint-be (unwrap-panic (as-max-len? 
                (unwrap-panic (slice? hash-bytes u0 u16)) 
                u16))))
            (normalized (mod hash-value u101))
        )
        (+ u100 normalized)
    )
)

(define-private (calculate-reward (amount uint) (blocks uint) (multiplier uint))
    ;; Calculate reward with compound interest approximation
    (let 
        (
            (base-reward (/ (* amount BASE-REWARD-RATE blocks) u525600))
            (bonus-reward (/ (* base-reward multiplier) u100))
        )
        bonus-reward
    )
)

(define-private (uint-to-buff (value uint))
    ;; Helper function to convert uint to buffer
    (unwrap-panic (to-consensus-buff? value))
)

(define-private (update-user-stats (user principal) (deposit uint) (withdrawal uint) (rewards uint) (vault-change int))
    (let 
        (
            (current-stats (default-to 
                {total-deposited: u0, total-withdrawn: u0, total-rewards: u0, vault-count: u0}
                (map-get? user-stats user)))
        )
        (map-set user-stats user {
            total-deposited: (+ (get total-deposited current-stats) deposit),
            total-withdrawn: (+ (get total-withdrawn current-stats) withdrawal),
            total-rewards: (+ (get total-rewards current-stats) rewards),
            vault-count: (if (< vault-change 0)
                (- (get vault-count current-stats) u1)
                (+ (get vault-count current-stats) u1))
        })
    )
)

(define-private (add-vault-to-user (user principal) (vault-id uint))
    (let 
        (
            (current-list (default-to (list) (map-get? user-vault-ids user)))
        )
        (map-set user-vault-ids user (unwrap-panic (as-max-len? (append current-list vault-id) u10)))
    )
)

(define-private (remove-vault-from-user (user principal) (vault-id uint))
    (let 
        (
            (current-list (default-to (list) (map-get? user-vault-ids user)))
        )
        (map-set user-vault-ids user (filter is-not-vault-id current-list))
    )
)

(define-private (is-not-vault-id (id uint))
    (not (is-eq id (var-get vault-nonce)))
)

;; Public Functions

(define-public (create-vault (amount uint) (lock-blocks uint))
    ;; Create a new time-locked vault
    (let 
        (
            (vault-id (+ (var-get vault-nonce) u1))
            (unlock-block (+ burn-block-height lock-blocks))
            (user-vaults (default-to (list) (map-get? user-vault-ids tx-sender)))
            (quantum-bonus (calculate-quantum-bonus (+ burn-block-height vault-id amount)))
        )
        ;; Validations
        (asserts! (>= amount MIN-DEPOSIT) ERR-INVALID-AMOUNT)
        (asserts! (<= amount MAX-DEPOSIT) ERR-INVALID-AMOUNT)
        (asserts! (>= lock-blocks MIN-LOCK-BLOCKS) ERR-INVALID-DURATION)
        (asserts! (<= lock-blocks MAX-LOCK-BLOCKS) ERR-INVALID-DURATION)
        (asserts! (< (len user-vaults) MAX-VAULTS-PER-USER) ERR-EXCEEDED-MAX-VAULTS)
        
        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        ;; Create vault
        (map-set vaults vault-id {
            owner: tx-sender,
            amount: amount,
            reward-earned: (calculate-reward amount lock-blocks quantum-bonus),
            lock-block: burn-block-height,
            unlock-block: unlock-block,
            is-active: true,
            delegated-to: none,
            bonus-multiplier: quantum-bonus
        })
        
        ;; Update state
        (var-set vault-nonce vault-id)
        (var-set total-locked (+ (var-get total-locked) amount))
        (add-vault-to-user tx-sender vault-id)
        (update-user-stats tx-sender amount u0 u0 1)
        
        (ok vault-id)
    )
)

(define-public (withdraw-vault (vault-id uint))
    ;; Withdraw from vault when unlocked
    (let 
        (
            (vault (unwrap! (map-get? vaults vault-id) ERR-VAULT-NOT-FOUND))
            (is-owner (is-eq tx-sender (get owner vault)))
            (delegation-data (map-get? delegation-permissions {owner: (get owner vault), delegate: tx-sender}))
            (has-delegation (match delegation-data
                del-data (get can-withdraw del-data)
                false))
        )
        ;; Authorization check
        (asserts! (or is-owner has-delegation) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active vault) ERR-VAULT-NOT-FOUND)
        (asserts! (>= burn-block-height (get unlock-block vault)) ERR-VAULT-LOCKED)
        
        ;; Calculate total payout
        (let 
            (
                (total-payout (+ (get amount vault) (get reward-earned vault)))
            )
            ;; Transfer funds
            (try! (as-contract (stx-transfer? total-payout tx-sender (get owner vault))))
            
            ;; Update vault status
            (map-set vaults vault-id (merge vault {is-active: false}))
            
            ;; Update state
            (var-set total-locked (- (var-get total-locked) (get amount vault)))
            (var-set total-rewards-paid (+ (var-get total-rewards-paid) (get reward-earned vault)))
            (remove-vault-from-user (get owner vault) vault-id)
            (update-user-stats (get owner vault) u0 total-payout (get reward-earned vault) -1)
            
            (ok total-payout)
        )
    )
)

(define-public (emergency-withdraw (vault-id uint))
    ;; Emergency withdrawal with penalty
    (let 
        (
            (vault (unwrap! (map-get? vaults vault-id) ERR-VAULT-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get owner vault)) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active vault) ERR-VAULT-NOT-FOUND)
        
        ;; Calculate penalty
        (let 
            (
                (penalty-amount (/ (* (get amount vault) EARLY-WITHDRAWAL-PENALTY) u100))
                (withdraw-amount (- (get amount vault) penalty-amount))
            )
            ;; Transfer funds with penalty
            (try! (as-contract (stx-transfer? withdraw-amount tx-sender (get owner vault))))
            
            ;; Add penalty to reward pool
            (var-set reward-pool (+ (var-get reward-pool) penalty-amount))
            
            ;; Update vault
            (map-set vaults vault-id (merge vault {is-active: false}))
            
            ;; Update state
            (var-set total-locked (- (var-get total-locked) (get amount vault)))
            (remove-vault-from-user tx-sender vault-id)
            (update-user-stats tx-sender u0 withdraw-amount u0 -1)
            
            (ok withdraw-amount)
        )
    )
)

(define-public (delegate-vault-access (vault-id uint) (delegate principal) (can-withdraw bool) (expires-in uint))
    ;; Delegate vault access to another principal
    (let 
        (
            (vault (unwrap! (map-get? vaults vault-id) ERR-VAULT-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get owner vault)) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-eq tx-sender delegate)) ERR-SELF-DELEGATION)
        (asserts! (get is-active vault) ERR-VAULT-NOT-FOUND)
        
        ;; Set delegation permissions
        (map-set delegation-permissions 
            {owner: tx-sender, delegate: delegate}
            {can-withdraw: can-withdraw, expires-at: (+ burn-block-height expires-in)}
        )
        
        ;; Update vault delegation
        (map-set vaults vault-id (merge vault {delegated-to: (some delegate)}))
        
        (ok true)
    )
)

(define-public (revoke-delegation (vault-id uint))
    ;; Revoke delegation for a vault
    (let 
        (
            (vault (unwrap! (map-get? vaults vault-id) ERR-VAULT-NOT-FOUND))
            (delegate (unwrap! (get delegated-to vault) ERR-NO-DELEGATION))
        )
        (asserts! (is-eq tx-sender (get owner vault)) ERR-NOT-AUTHORIZED)
        
        ;; Remove delegation
        (map-delete delegation-permissions {owner: tx-sender, delegate: delegate})
        (map-set vaults vault-id (merge vault {delegated-to: none}))
        
        (ok true)
    )
)

(define-public (compound-vault (vault-id uint))
    ;; Compound rewards back into the vault
    (let 
        (
            (vault (unwrap! (map-get? vaults vault-id) ERR-VAULT-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get owner vault)) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active vault) ERR-VAULT-NOT-FOUND)
        (asserts! (< burn-block-height (get unlock-block vault)) ERR-VAULT-LOCKED)
        
        ;; Add rewards to principal
        (let 
            (
                (new-amount (+ (get amount vault) (get reward-earned vault)))
                (remaining-blocks (- (get unlock-block vault) burn-block-height))
                (new-bonus (calculate-quantum-bonus (+ burn-block-height vault-id)))
                (new-reward (calculate-reward new-amount remaining-blocks new-bonus))
            )
            ;; Update vault with compounded amount
            (map-set vaults vault-id (merge vault {
                amount: new-amount,
                reward-earned: new-reward,
                bonus-multiplier: new-bonus
            }))
            
            (ok new-amount)
        )
    )
)

;; Read-only Functions

(define-read-only (get-vault-info (vault-id uint))
    (map-get? vaults vault-id)
)

(define-read-only (get-user-vaults (user principal))
    (default-to (list) (map-get? user-vault-ids user))
)

(define-read-only (get-user-statistics (user principal))
    (default-to 
        {total-deposited: u0, total-withdrawn: u0, total-rewards: u0, vault-count: u0}
        (map-get? user-stats user)
    )
)

(define-read-only (get-protocol-stats)
    {
        total-locked: (var-get total-locked),
        total-rewards-paid: (var-get total-rewards-paid),
        reward-pool: (var-get reward-pool),
        total-vaults: (var-get vault-nonce)
    }
)

(define-read-only (calculate-current-reward (vault-id uint))
    (let 
        (
            (vault (unwrap! (map-get? vaults vault-id) (ok u0)))
            (blocks-elapsed (- burn-block-height (get lock-block vault)))
            (total-lock-blocks (- (get unlock-block vault) (get lock-block vault)))
            (progress-ratio (/ (* blocks-elapsed u100) total-lock-blocks))
        )
        (ok (/ (* (get reward-earned vault) progress-ratio) u100))
    )
)

(define-read-only (get-delegation-info (owner principal) (delegate principal))
    (map-get? delegation-permissions {owner: owner, delegate: delegate})
)

(define-read-only (estimate-reward (amount uint) (lock-blocks uint))
    (let 
        (
            (estimated-bonus u150) ;; Average bonus multiplier
        )
        (ok (calculate-reward amount lock-blocks estimated-bonus))
    )
)