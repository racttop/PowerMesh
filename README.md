# PowerMesh

Electrical infrastructure modernization protocol creating synthetic exposure to transmission system upgrades, battery storage deployment, and renewable integration capacity expansion.

## Overview

PowerMesh is a decentralized finance protocol built on the Stacks blockchain using Clarity smart contracts. It enables users to gain diversified synthetic exposure to critical electrical infrastructure projects through a tokenized investment mechanism. The protocol manages capital allocation across three infrastructure categories: transmission systems, battery storage, and renewable energy integration.

## Features

- **Synthetic Infrastructure Exposure**: Gain exposure to electrical infrastructure projects without direct asset ownership
- **Diversified Allocation**: Automatic distribution across transmission (40%), battery storage (30%), and renewable integration (30%) sectors
- **Fungible Token (PMT)**: PowerMesh Token representing protocol shares, minted 1:1 with net deposits
- **Infrastructure NFTs**: Non-fungible tokens representing ownership stakes in specific infrastructure projects
- **Yield Generation**: Block-based yield accumulation calculated over approximately 52,560 blocks per year
- **Project Registry**: On-chain registry of infrastructure projects with capacity tracking
- **Flexible Withdrawals**: Proportional position reduction with maintained exposure ratios
- **Admin Controls**: Protocol pause functionality, operator management, and allocation adjustment

## Technical Specifications

| Parameter | Value |
|-----------|-------|
| Blockchain | Stacks |
| Language | Clarity (Version 3) |
| Protocol Fee | 0.5% (50 basis points) |
| Yield Precision | 6 decimal places (1,000,000) |
| Default Transmission Allocation | 40% |
| Default Battery Allocation | 30% |
| Default Renewable Allocation | 30% |

### Project Types

| Type ID | Category |
|---------|----------|
| 1 | Transmission System Upgrade |
| 2 | Battery Storage Deployment |
| 3 | Renewable Integration Capacity |

### Error Codes

| Code | Description |
|------|-------------|
| u100 | Not authorized |
| u101 | Invalid amount |
| u102 | Insufficient balance |
| u103 | Project not found |
| u104 | Project inactive |
| u105 | Invalid project type |
| u106 | Already exists |
| u107 | Capacity exceeded |
| u108 | Invalid state |
| u109 | Zero value |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (latest version)
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (optional, for deployment)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/powermesh.git
cd powermesh/PowerMesh_contract
```

2. Install dependencies and verify setup:
```bash
clarinet check
```

3. Run the test suite:
```bash
clarinet test
```

4. Launch the local console for interactive testing:
```bash
clarinet console
```

## Usage Examples

### Initialize a Position

Before depositing, users must initialize their position:

```clarity
(contract-call? .PowerMesh initialize-position)
```

### Deposit STX

Deposit STX to receive synthetic exposure and PMT tokens:

```clarity
;; Deposit 1000 STX (in microSTX)
(contract-call? .PowerMesh deposit u1000000000)
```

The deposit is automatically allocated:
- 40% to transmission exposure
- 30% to battery storage exposure
- 30% to renewable integration exposure

### Check Position

Query your current position and exposure:

```clarity
(contract-call? .PowerMesh get-user-position tx-sender)
```

### Claim Yield

Claim accumulated yield as PMT tokens:

```clarity
(contract-call? .PowerMesh claim-yield)
```

### Withdraw Funds

Withdraw STX from the protocol:

```clarity
;; Withdraw 500 STX worth of position
(contract-call? .PowerMesh withdraw u500000000)
```

### Allocate to Specific Project

Allocate your position to a specific infrastructure project:

```clarity
;; Allocate 100 units to project ID 1
(contract-call? .PowerMesh allocate-to-project u1 u100)
```

### Mint Infrastructure NFT

Convert project allocation into a tradeable NFT:

```clarity
;; Mint NFT for project 1 with 50 capacity share
(contract-call? .PowerMesh mint-infrastructure-asset u1 u50)
```

### Transfer Tokens

Transfer PMT tokens to another address:

```clarity
(contract-call? .PowerMesh transfer-tokens u1000 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## Contract Functions Documentation

### Public Functions

#### User Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `initialize-position` | None | Creates initial position for the caller |
| `deposit` | `amount: uint` | Deposits STX and mints PMT tokens |
| `withdraw` | `amount: uint` | Withdraws STX and burns PMT tokens |
| `claim-yield` | None | Claims accumulated yield as PMT tokens |
| `allocate-to-project` | `project-id: uint, amount: uint` | Allocates position to specific project |
| `mint-infrastructure-asset` | `project-id: uint, capacity-share: uint` | Mints NFT for project allocation |
| `transfer-asset` | `asset-id: uint, recipient: principal` | Transfers infrastructure NFT |
| `transfer-tokens` | `amount: uint, recipient: principal` | Transfers PMT tokens |

#### Admin Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-project` | `name: string-ascii, project-type: uint, total-capacity: uint, annual-yield-rate: uint` | Registers new infrastructure project |
| `update-allocations` | `transmission: uint, battery: uint, renewable: uint` | Updates sector allocation percentages |
| `toggle-project-status` | `project-id: uint` | Activates/deactivates a project |
| `add-operator` | `operator: principal` | Adds authorized operator |
| `remove-operator` | `operator: principal` | Removes authorized operator |
| `set-protocol-paused` | `paused: bool` | Pauses/unpauses the protocol |
| `transfer-admin` | `new-admin: principal` | Transfers admin role |
| `withdraw-fees` | `amount: uint` | Withdraws collected protocol fees |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-protocol-stats` | None | Protocol TVL, fees, project count, allocation settings |
| `get-user-position` | `user: principal` | User's position details and exposures |
| `get-pending-yield` | `user: principal` | Calculated pending yield amount |
| `get-project` | `project-id: uint` | Project details and capacity |
| `get-user-project-allocation` | `user: principal, project-id: uint` | User's allocation to specific project |
| `get-asset-metadata` | `asset-id: uint` | NFT metadata including project and capacity |
| `get-token-balance` | `user: principal` | PMT token balance |
| `get-total-supply` | None | Total PMT tokens in circulation |
| `is-operator` | `user: principal` | Whether address is authorized operator |
| `get-admin` | None | Current admin address |
| `get-project-type-name` | `project-type: uint` | Human-readable project type name |

## Deployment Guide

### Testnet Deployment

1. Configure your Clarinet.toml for testnet:
```toml
[network]
name = "testnet"
```

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet
2. Configure mainnet deployment settings
3. Deploy with appropriate STX for transaction fees:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

### Post-Deployment Setup

1. Register initial infrastructure projects:
```clarity
(contract-call? .PowerMesh register-project "Grid Modernization Alpha" u1 u1000000 u500)
```

2. Add authorized operators if needed:
```clarity
(contract-call? .PowerMesh add-operator 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

3. Verify protocol stats:
```clarity
(contract-call? .PowerMesh get-protocol-stats)
```

## Security Notes

### Access Control

- **Admin Role**: Single admin principal with full protocol control. Can be transferred but not revoked.
- **Operators**: Authorized addresses that can register projects and toggle project status, but cannot modify core protocol parameters.
- **Protocol Pause**: Admin can pause all deposits and withdrawals in case of emergency.

### Key Considerations

1. **Single Admin Risk**: The protocol relies on a single admin address. Consider implementing a multi-signature or DAO governance mechanism for production deployments.

2. **No Timelock**: Admin functions execute immediately without delay. Consider adding timelock mechanisms for sensitive operations.

3. **Withdrawal Logic**: The withdraw function transfers STX back to `tx-sender` using `as-contract`, ensure proper testing of this flow.

4. **Integer Division**: Yield calculations use integer division which may result in minor rounding losses.

5. **Capacity Tracking**: Project capacity is tracked but not enforced at the protocol level for existing allocations.

6. **Fee Collection**: Protocol fees accumulate in the contract and must be manually withdrawn by the admin.

### Audit Recommendations

Before mainnet deployment:
- Conduct a professional security audit
- Test all edge cases with varying amounts
- Verify yield calculations over extended periods
- Test pause/unpause functionality thoroughly
- Validate NFT minting and transfer flows

## Data Structures

### User Position
```clarity
{
    total-deposited: uint,
    transmission-exposure: uint,
    battery-exposure: uint,
    renewable-exposure: uint,
    last-claim-height: uint,
    accumulated-yield: uint
}
```

### Project
```clarity
{
    name: (string-ascii 64),
    project-type: uint,
    total-capacity: uint,
    utilized-capacity: uint,
    annual-yield-rate: uint,
    is-active: bool,
    created-at: uint,
    last-updated: uint
}
```

### Asset Metadata
```clarity
{
    project-id: uint,
    owner: principal,
    capacity-share: uint,
    minted-at: uint
}
```

## License

This project is provided as-is. Please review and modify according to your licensing requirements.

## Contributing

Contributions are welcome. Please ensure all changes pass `clarinet check` and include appropriate tests.
