# 🪴 **EcoStack Protocol**

**Proof-of-Impact Staking — Where Bitcoin L2 Meets Environmental Accountability**

---

## 📘 Overview

**EcoStack Protocol** is a **Bitcoin-secured Proof-of-Impact staking system** built on **Stacks**.
It introduces an innovative staking model that directly ties **STX yield generation** to **real-world environmental impact**.

By transforming **STX holdings into verified carbon credit funding**, EcoStack enables stakers to earn sustainable rewards while actively supporting **on-chain climate action projects** — all transparently verified through **oracle data** and **immutable impact tracking** on the Stacks blockchain.

---

## 🌍 System Overview

EcoStack aligns decentralized finance incentives with measurable ecological outcomes through three key pillars:

1. **Impact-Linked Staking** — STX holders stake tokens to earn yield proportional to their stake duration and contribution.
2. **Carbon Credit Integration** — Staked capital partially flows into **verified carbon projects**, funding real-world climate initiatives.
3. **Oracle-Driven Verification** — On-chain oracles validate environmental data (e.g., CO₂ retired), ensuring accountability and transparency.

### Key Features

* **Bitcoin-secured** environmental staking
* **Non-custodial** architecture with full user sovereignty
* **Automated impact recording** via authorized oracles
* **Transparent rewards distribution**
* **Immutable carbon project registry**
* **Emergency governance controls** for protocol stability

---

## ⚙️ Contract Architecture

The EcoStack Clarity contract is modularly designed with **well-defined domains** for staking, treasury, rewards, and impact management.

### 1. **Staking Module**

Handles all user staking, unstaking, and yield logic.

* `stake(amount)` — Locks STX into the protocol.
* `initiate-unstake(amount)` — Starts unbonding process with delay (`UNBONDING_PERIOD`).
* `complete-unstake()` — Completes withdrawal after lock period.
* `get-pending-rewards(staker)` — Calculates accrued rewards.

**State Variables:**

* `total-staked` — Global total of all active stakes.
* `stakes` — User-specific stake records.
* `rewards-claimed` — Tracks cumulative user rewards.

---

### 2. **Rewards & Treasury Module**

Manages staking rewards, funding, and fee distribution.

* `fund-reward-pool(amount)` — Adds funds for staking rewards.
* `claim-rewards()` — Enables users to withdraw accumulated yield.
* `transfer-to-treasury(amount)` — Moves funds into protocol treasury.

**State Variables:**

* `reward-pool` — Active reward balance available.
* `treasury-balance` — EcoStack protocol reserve.
* `total-rewards-distributed` — Cumulative yield disbursed.

---

### 3. **Oracle & Impact Module**

Connects the on-chain economy with verified environmental outcomes.

* `set-oracle-address(principal)` — Assigns authorized oracle address.
* `add-carbon-project(name, verification-hash)` — Registers new verified carbon offset project.
* `record-impact-event(project-id, co2-amount, verification-data, verra-id)` — Logs oracle-verified CO₂ reduction events.
* `fund-project(project-id, amount)` — Allocates treasury funding to active projects.

**State Variables:**

* `oracle-address` — Current trusted oracle.
* `carbon-projects` — Registry of all projects (with funding and impact metrics).
* `impact-events` — On-chain record of all verified CO₂ events.
* `total-co2-retired` — Aggregated metric for total verified carbon offset.

---

### 4. **Governance & Safety**

Protocol owner (contract deployer) retains essential administrative control.

* `emergency-pause()` / `emergency-unpause()` — Safeguards against unexpected behavior or exploits.
* `protocol-paused` — Global state toggle for pausing core functions.

---

## 🧩 Data Architecture

| **Component**                     | **Type**                                                                               | **Purpose**                  |
| --------------------------------- | -------------------------------------------------------------------------------------- | ---------------------------- |
| `stakes`                          | map(principal → {amount, stake-height, unbonding-height})                              | User stake tracking          |
| `rewards-claimed`                 | map(principal → uint)                                                                  | Claimed rewards history      |
| `carbon-projects`                 | map(uint → {name, total-funding, co2-retired, verification-hash, active, last-update}) | Carbon project registry      |
| `impact-events`                   | map(uint → {project-id, co2-amount, verification-data, verra-id, timestamp})           | Impact verification logs     |
| `oracle-address`                  | optional principal                                                                     | Trusted verifier identity    |
| `reward-pool`, `treasury-balance` | uint                                                                                   | Economic state               |
| `total-co2-retired`               | uint                                                                                   | Global climate impact metric |

---

## 🔄 Data Flow (Simplified)

1. **Stake STX → Earn Yield**

   * User stakes STX via `stake()`.
   * Contract locks funds and updates `total-staked`.
   * Rewards accrue per block.

2. **Protocol Treasury → Funds Carbon Projects**

   * Admin or DAO funds projects via `fund-project()`.
   * Oracle verifies project outcomes (`record-impact-event()`).
   * Verified CO₂ offsets recorded on-chain.

3. **Impact Feedback Loop**

   * Each impact event increases `total-co2-retired`.
   * User impact share computed in `calculate-user-impact(staker)` — proportional to their staked contribution.

---

## 🪙 Constants & Parameters

| **Constant**       | **Value**               | **Description**             |
| ------------------ | ----------------------- | --------------------------- |
| `MIN_STAKE_AMOUNT` | `1 STX`                 | Minimum stake threshold     |
| `UNBONDING_PERIOD` | `~7 days (1008 blocks)` | Lock period for unstaking   |
| `PROTOCOL_FEE_BPS` | `1000 (10%)`            | Protocol fee rate           |
| `BASIS_POINTS`     | `10000`                 | For percentage calculations |

---

## 🔐 Security & Governance

EcoStack adheres to **defensive Clarity design principles**:

* Strict authorization for treasury and oracle operations
* Protocol-level pausing for emergency recovery
* Deterministic reward calculations (no floating-point or external randomness)
* Oracle-controlled CO₂ verification to prevent spoofing

Future governance iterations can transition ownership to a **DAO-controlled multisig**, allowing decentralized upgrades and funding allocation.

---

## 📊 Example Query Functions

* `get-stake(principal)` → returns user stake details
* `get-reward-pool-status()` → returns treasury and reward pool state
* `get-carbon-project(project-id)` → fetch project metadata
* `get-total-environmental-impact()` → global CO₂ and project stats
* `calculate-user-impact(principal)` → proportional user contribution to total CO₂ retired

---

## 🧠 Design Philosophy

EcoStack redefines staking not merely as a financial instrument, but as a **mechanism for planetary impact**.
It transforms passive yield generation into **Proof-of-Impact**, ensuring that every STX locked contributes toward measurable, verified environmental benefit — transparently anchored to Bitcoin’s immutability.

---

## 🏁 Summary

| **Category**        | **Description**                                           |
| ------------------- | --------------------------------------------------------- |
| **Protocol Name**   | EcoStack                                                  |
| **Type**            | Proof-of-Impact Staking                                   |
| **Network**         | Stacks (Bitcoin Layer 2)                                  |
| **Core Value**      | Sustainable yield through verifiable environmental action |
| **Security Anchor** | Bitcoin finality via Stacks chain                         |
| **Oracle Role**     | Verifies climate impact data                              |
| **Governance**      | Owner-controlled (DAO-ready)                              |

---

**Developed by:**
*Stacks Protocol Contributors — Senior Clarity Engineering Team*
*Empowering Bitcoin DeFi for a sustainable future 🌱*
