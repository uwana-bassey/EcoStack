;; Title: EcoStack Protocol
;; Summary: Proof-of-Impact staking where Bitcoin L2 meets environmental accountability
;; Description: 
;; A decentralized staking mechanism that transforms STX holdings into verified carbon credit funding.
;; Stakers earn yield while directly supporting climate action projects validated through oracle verification.
;; Built on Stacks to leverage Bitcoin's security for transparent environmental impact tracking.

;; ERROR CONSTANTS

(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_BALANCE (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_UNSTAKING_LOCKED (err u103))
(define-constant ERR_NO_STAKE_FOUND (err u104))
(define-constant ERR_INVALID_TREASURY_OPERATION (err u105))
(define-constant ERR_INSUFFICIENT_TREASURY (err u106))
(define-constant ERR_INVALID_ORACLE_DATA (err u107))
(define-constant ERR_ORACLE_NOT_AUTHORIZED (err u108))
(define-constant ERR_PROJECT_NOT_FOUND (err u109))

;; PROTOCOL CONSTANTS

(define-constant CONTRACT_OWNER tx-sender)
(define-constant UNBONDING_PERIOD u1008) ;; 7 days in blocks (~10min blocks)
(define-constant MIN_STAKE_AMOUNT u1000000) ;; 1 STX minimum
(define-constant PROTOCOL_FEE_BPS u1000) ;; 10% protocol fee (1000 basis points)
(define-constant BASIS_POINTS u10000)

;; DATA VARIABLES

;; Core protocol state
(define-data-var total-staked uint u0)
(define-data-var protocol-paused bool false)

;; Rewards management
(define-data-var reward-pool uint u0)
(define-data-var total-rewards-distributed uint u0)
(define-data-var treasury-balance uint u0)
(define-data-var last-reward-update uint u0)

;; Impact tracking
(define-data-var oracle-address (optional principal) none)
(define-data-var total-co2-retired uint u0)

;; DATA MAPS

;; User stakes
(define-map stakes
    principal
    {
        amount: uint,
        stake-height: uint,
        unbonding-height: (optional uint),
    }
)

;; Rewards tracking
(define-map rewards-claimed
    principal
    uint
)

(define-map reward-rates
    uint ;; stacks-block height
    uint ;; reward rate per block per STX staked
)

;; Carbon projects
(define-map carbon-projects
    uint ;; project-id
    {
        name: (string-ascii 64),
        total-funding: uint,
        co2-retired: uint,
        verification-hash: (string-ascii 64),
        active: bool,
        last-update: uint,
    }
)

;; Impact events
(define-map impact-events
    uint ;; event-id
    {
        project-id: uint,
        co2-amount: uint,
        verification-data: (string-ascii 128),
        timestamp: uint,
        verra-id: (string-ascii 32),
    }
)

;; Counters
(define-map project-counter uint uint)
(define-map event-counter uint uint)

;; STAKING FUNCTIONS

(define-public (stake (amount uint))
    (let (
            (staker tx-sender)
            (current-stake (default-to 
                {
                    amount: u0,
                    stake-height: u0,
                    unbonding-height: none,
                }
                (map-get? stakes staker)
            ))
        )
        (asserts! (not (var-get protocol-paused)) ERR_NOT_AUTHORIZED)
        (asserts! (>= amount MIN_STAKE_AMOUNT) ERR_INVALID_AMOUNT)
        (asserts! (is-none (get unbonding-height current-stake)) ERR_UNSTAKING_LOCKED)

        (try! (stx-transfer? amount staker (as-contract tx-sender)))

        (map-set stakes staker {
            amount: (+ (get amount current-stake) amount),
            stake-height: (if (is-eq (get amount current-stake) u0)
                stacks-block-height
                (get stake-height current-stake)
            ),
            unbonding-height: none,
        })

        (var-set total-staked (+ (var-get total-staked) amount))
        
        (print {
            event: "stake",
            staker: staker,
            amount: amount,
            total-staked: (var-get total-staked),
        })
        
        (ok amount)
    )
)

(define-public (initiate-unstake (amount uint))
    (let (
            (staker tx-sender)
            (current-stake (unwrap! (map-get? stakes staker) ERR_NO_STAKE_FOUND))
        )
        (asserts! (not (var-get protocol-paused)) ERR_NOT_AUTHORIZED)
        (asserts! (>= (get amount current-stake) amount) ERR_INSUFFICIENT_BALANCE)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (is-none (get unbonding-height current-stake)) ERR_UNSTAKING_LOCKED)

        (map-set stakes staker {
            amount: (get amount current-stake),
            stake-height: (get stake-height current-stake),
            unbonding-height: (some (+ stacks-block-height UNBONDING_PERIOD)),
        })

        (print {
            event: "initiate-unstake",
            staker: staker,
            amount: amount,
            unbonding-height: (+ stacks-block-height UNBONDING_PERIOD),
        })
        
        (ok (+ stacks-block-height UNBONDING_PERIOD))
    )
)

(define-public (complete-unstake)
    (let (
            (staker tx-sender)
            (current-stake (unwrap! (map-get? stakes staker) ERR_NO_STAKE_FOUND))
            (unbonding-height (unwrap! (get unbonding-height current-stake) ERR_UNSTAKING_LOCKED))
        )
        (asserts! (>= stacks-block-height unbonding-height) ERR_UNSTAKING_LOCKED)

        (let ((stake-amount (get amount current-stake)))
            (try! (as-contract (stx-transfer? stake-amount tx-sender staker)))

            (map-delete stakes staker)
            (var-set total-staked (- (var-get total-staked) stake-amount))

            (print {
                event: "complete-unstake",
                staker: staker,
                amount: stake-amount,
            })
            
            (ok stake-amount)
        )
    )
)

;; REWARDS FUNCTIONS

(define-public (claim-rewards)
    (let (
            (staker tx-sender)
            (current-stake (unwrap! (map-get? stakes staker) ERR_NO_STAKE_FOUND))
            (pending-rewards (get-pending-rewards staker))
        )
        (asserts! (> pending-rewards u0) ERR_INVALID_AMOUNT)
        (asserts! (<= pending-rewards (var-get reward-pool)) ERR_INSUFFICIENT_TREASURY)

        (try! (as-contract (stx-transfer? pending-rewards tx-sender staker)))

        (map-set rewards-claimed staker
            (+ (default-to u0 (map-get? rewards-claimed staker)) pending-rewards)
        )
        
        (var-set reward-pool (- (var-get reward-pool) pending-rewards))
        (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) pending-rewards))

        (print {
            event: "claim-rewards",
            staker: staker,
            amount: pending-rewards,
        })
        
        (ok pending-rewards)
    )
)

(define-public (fund-reward-pool (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)

        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set reward-pool (+ (var-get reward-pool) amount))

        (print {
            event: "fund-reward-pool",
            amount: amount,
            new-pool-balance: (var-get reward-pool),
        })
        
        (ok amount)
    )
)

;; TREASURY FUNCTIONS

(define-public (transfer-to-treasury (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (<= amount (stx-get-balance (as-contract tx-sender))) ERR_INSUFFICIENT_TREASURY)

        (try! (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER)))
        (var-set treasury-balance (+ (var-get treasury-balance) amount))

        (print {
            event: "treasury-transfer",
            amount: amount,
        })
        
        (ok amount)
    )
)

;; ORACLE & IMPACT TRACKING FUNCTIONS

(define-public (set-oracle-address (oracle principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (var-set oracle-address (some oracle))
        
        (print {
            event: "oracle-set",
            oracle: oracle,
        })
        
        (ok oracle)
    )
)

(define-public (add-carbon-project
        (name (string-ascii 64))
        (verification-hash (string-ascii 64))
    )
    (let ((project-id (+ (default-to u0 (map-get? project-counter u0)) u1)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)

        (map-set carbon-projects project-id {
            name: name,
            total-funding: u0,
            co2-retired: u0,
            verification-hash: verification-hash,
            active: true,
            last-update: stacks-block-height,
        })

        (map-set project-counter u0 project-id)
        
        (print {
            event: "project-added",
            project-id: project-id,
            name: name,
        })
        
        (ok project-id)
    )
)

(define-public (record-impact-event
        (project-id uint)
        (co2-amount uint)
        (verification-data (string-ascii 128))
        (verra-id (string-ascii 32))
    )
    (let (
            (event-id (+ (default-to u0 (map-get? event-counter u0)) u1))
            (oracle (var-get oracle-address))
        )
        (asserts! (is-some oracle) ERR_ORACLE_NOT_AUTHORIZED)
        (asserts! (is-eq tx-sender (unwrap-panic oracle)) ERR_ORACLE_NOT_AUTHORIZED)
        (asserts! (is-some (map-get? carbon-projects project-id)) ERR_PROJECT_NOT_FOUND)
        (asserts! (> co2-amount u0) ERR_INVALID_ORACLE_DATA)

        (let ((project (unwrap-panic (map-get? carbon-projects project-id))))
            (map-set carbon-projects project-id
                (merge project {
                    co2-retired: (+ (get co2-retired project) co2-amount),
                    last-update: stacks-block-height,
                })
            )

            (map-set impact-events event-id {
                project-id: project-id,
                co2-amount: co2-amount,
                verification-data: verification-data,
                timestamp: stacks-block-height,
                verra-id: verra-id,
            })

            (map-set event-counter u0 event-id)
            (var-set total-co2-retired (+ (var-get total-co2-retired) co2-amount))

            (print {
                event: "impact-recorded",
                project-id: project-id,
                co2-amount: co2-amount,
                verra-id: verra-id,
            })
            
            (ok event-id)
        )
    )
)

(define-public (fund-project
        (project-id uint)
        (amount uint)
    )
    (let ((project (unwrap! (map-get? carbon-projects project-id) ERR_PROJECT_NOT_FOUND)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (asserts! (get active project) ERR_INVALID_TREASURY_OPERATION)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)

        (map-set carbon-projects project-id
            (merge project {
                total-funding: (+ (get total-funding project) amount),
                last-update: stacks-block-height,
            })
        )

        (print {
            event: "project-funded",
            project-id: project-id,
            amount: amount,
        })
        
        (ok amount)
    )
)

;; PROTOCOL ADMINISTRATION

(define-public (emergency-pause)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (var-set protocol-paused true)
        
        (print { event: "protocol-paused" })
        (ok true)
    )
)

(define-public (emergency-unpause)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (var-set protocol-paused false)
        
        (print { event: "protocol-unpaused" })
        (ok true)
    )
)

;; READ-ONLY FUNCTIONS - STAKING

(define-read-only (get-stake (staker principal))
    (map-get? stakes staker)
)

(define-read-only (get-total-staked)
    (var-get total-staked)
)

(define-read-only (can-complete-unstake (staker principal))
    (match (map-get? stakes staker)
        current-stake (match (get unbonding-height current-stake)
            unbonding-height (>= stacks-block-height unbonding-height)
            false
        )
        false
    )
)

(define-read-only (get-protocol-status)
    {
        total-staked: (var-get total-staked),
        protocol-paused: (var-get protocol-paused),
    }
)

;; READ-ONLY FUNCTIONS - REWARDS

(define-read-only (get-pending-rewards (staker principal))
    (match (map-get? stakes staker)
        current-stake (let (
                (stake-amount (get amount current-stake))
                (stake-start (get stake-height current-stake))
                (blocks-staked (- stacks-block-height stake-start))
                (claimed-rewards (default-to u0 (map-get? rewards-claimed staker)))
                (base-reward (/ (* stake-amount blocks-staked) u100000))
            )
            (if (> base-reward claimed-rewards)
                (- base-reward claimed-rewards)
                u0
            )
        )
        u0
    )
)

(define-read-only (get-reward-pool-status)
    {
        reward-pool: (var-get reward-pool),
        total-rewards-distributed: (var-get total-rewards-distributed),
        treasury-balance: (var-get treasury-balance),
    }
)

(define-read-only (get-staker-info (staker principal))
    (match (map-get? stakes staker)
        current-stake
        {
            stake: (some current-stake),
            pending-rewards: (get-pending-rewards staker),
            total-claimed: (default-to u0 (map-get? rewards-claimed staker)),
        }
        {
            stake: none,
            pending-rewards: u0,
            total-claimed: u0,
        }
    )
)

;; READ-ONLY FUNCTIONS - IMPACT TRACKING

(define-read-only (get-carbon-project (project-id uint))
    (map-get? carbon-projects project-id)
)

(define-read-only (get-impact-event (event-id uint))
    (map-get? impact-events event-id)
)

(define-read-only (get-total-environmental-impact)
    {
        total-co2-retired: (var-get total-co2-retired),
        total-projects: (default-to u0 (map-get? project-counter u0)),
        total-events: (default-to u0 (map-get? event-counter u0)),
    }
)

(define-read-only (calculate-user-impact (staker principal))
    (let (
            (stake-info (map-get? stakes staker))
            (total-staked-amount (var-get total-staked))
            (total-co2 (var-get total-co2-retired))
        )
        (match stake-info
            user-stake (if (> total-staked-amount u0)
                (/ (* (get amount user-stake) total-co2) total-staked-amount)
                u0
            )
            u0
        )
    )
)

(define-read-only (get-oracle-info)
    {
        oracle-address: (var-get oracle-address),
        total-co2-retired: (var-get total-co2-retired),
    }
)