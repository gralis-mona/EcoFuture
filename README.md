# EcoFuture

A Clarity smart contract for creating and trading synthetic carbon credit futures and forward contracts on the Stacks blockchain. EcoFuture enables price discovery and risk management for carbon markets through decentralized finance (DeFi) derivatives.

## Overview

EcoFuture provides a decentralized platform for carbon credit derivatives trading, allowing market participants to hedge risk, speculate on carbon credit prices, and facilitate price discovery without requiring physical delivery of carbon credits. The contract implements a collateralized derivatives system with position tracking, open interest monitoring, and automated settlement mechanisms.

## Features

- **Synthetic Derivatives**: Create futures and forward contracts for carbon credits without physical asset custody
- **Flexible Contract Creation**: Define custom contract specifications including strike price, contract size, and maturity
- **Position Management**: Open and close long or short positions with automated profit and loss calculations
- **Collateral System**: 150% minimum collateralization ratio to ensure position security
- **Real-time Price Oracle**: Integrated price feed for accurate position valuation and settlement
- **Open Interest Tracking**: Monitor total long and short positions across all contracts
- **Automated Settlement**: Contract settlement at maturity with oracle-based final pricing
- **Position Sizing**: Support for partial position closes and incremental position building
- **Security Controls**: Admin functions for emergency pause and oracle price updates

## Technical Specifications

### Blockchain Platform
- **Blockchain**: Stacks
- **Language**: Clarity (Version 3)
- **Epoch**: Latest

### Contract Constants
- **Minimum Collateral Ratio**: 150% (15000 basis points)
- **Basis Points**: 10,000
- **Price Units**: Micro-units (1/1,000,000)

### Data Structures

#### Contracts Map
Stores all futures and forward contract specifications:
- Contract ID (unique identifier)
- Contract type (FUTURE or FORWARD)
- Underlying asset identifier
- Strike price
- Contract size
- Maturity block height
- Creation timestamp
- Creator principal
- Settlement status and price

#### Positions Map
Tracks individual positions per participant:
- Position type (LONG or SHORT)
- Quantity held
- Entry price
- Collateral locked
- Realized profit and loss

#### Collateral Balances Map
Maintains collateral deposits per principal

#### Open Interest Map
Aggregates market data per contract:
- Total long positions
- Total short positions
- Last traded price

## Installation

### Prerequisites

- Node.js (v16 or higher)
- Clarinet CLI tool
- Git

### Setup Steps

1. Clone the repository:
```bash
git clone <repository-url>
cd EcoFuture
```

2. Install dependencies:
```bash
cd EcoFuture_contract
npm install
```

3. Verify installation:
```bash
clarinet --version
```

## Usage Examples

### 1. Deposit Collateral

Before trading, participants must deposit collateral:

```clarity
(contract-call? .EcoFuture deposit-collateral u1000000)
```

### 2. Create a New Contract

Create a futures contract for carbon credits:

```clarity
(contract-call? .EcoFuture create-contract
    "FUTURE"                  ;; contract-type
    "CARBON-CREDIT"          ;; underlying-asset
    u50000000               ;; strike-price (50 units in micro-units)
    u100                    ;; contract-size (100 carbon credits)
    u1440)                  ;; maturity-blocks (approx 10 days)
```

Returns the new contract ID for reference.

### 3. Open a Long Position

Take a long position on a contract:

```clarity
(contract-call? .EcoFuture open-position
    u1                      ;; contract-id
    "LONG"                  ;; position-type
    u10                     ;; quantity
    u50000000)             ;; price
```

### 4. Open a Short Position

Take a short position on a contract:

```clarity
(contract-call? .EcoFuture open-position
    u1                      ;; contract-id
    "SHORT"                 ;; position-type
    u10                     ;; quantity
    u50000000)             ;; price
```

### 5. Close a Position

Close part or all of a position:

```clarity
(contract-call? .EcoFuture close-position
    u1                      ;; contract-id
    u5)                     ;; quantity to close
```

### 6. Check Position Status

Query position details:

```clarity
(contract-call? .EcoFuture get-position u1 tx-sender)
```

### 7. View Contract Details

Retrieve contract information:

```clarity
(contract-call? .EcoFuture get-contract u1)
```

### 8. Check Collateral Balance

View available collateral:

```clarity
(contract-call? .EcoFuture get-collateral-balance tx-sender)
```

## Contract Functions Documentation

### Public Functions

#### deposit-collateral
```clarity
(deposit-collateral (amount uint)) -> (response uint uint)
```
Deposits collateral to participate in derivatives trading. Amount must be greater than zero.

#### withdraw-collateral
```clarity
(withdraw-collateral (amount uint)) -> (response uint uint)
```
Withdraws available collateral not locked in positions. Validates sufficient balance.

#### create-contract
```clarity
(create-contract
    (contract-type (string-ascii 10))
    (underlying-asset (string-ascii 20))
    (strike-price uint)
    (contract-size uint)
    (maturity-blocks uint)) -> (response uint uint)
```
Creates a new futures or forward contract with specified parameters. Returns contract ID.

#### open-position
```clarity
(open-position
    (contract-id uint)
    (position-type (string-ascii 10))
    (quantity uint)
    (price uint)) -> (response bool uint)
```
Opens or adds to a long or short position. Requires sufficient collateral (150% of position value).

#### close-position
```clarity
(close-position (contract-id uint) (quantity uint)) -> (response int uint)
```
Closes partial or full position, calculates and realizes profit/loss, releases collateral.

#### settle-contract
```clarity
(settle-contract (contract-id uint) (settlement-price uint)) -> (response bool uint)
```
Settles contract at maturity using provided settlement price. Admin-only function.

#### update-oracle-price
```clarity
(update-oracle-price (new-price uint)) -> (response uint uint)
```
Updates the oracle price feed. Admin-only function for price maintenance.

#### set-contract-pause
```clarity
(set-contract-pause (paused bool)) -> (response bool uint)
```
Pauses or unpauses all contract operations. Emergency admin function.

### Read-Only Functions

#### get-contract
```clarity
(get-contract (contract-id uint)) -> (optional contract-data)
```
Returns complete contract details for the specified contract ID.

#### get-position
```clarity
(get-position (contract-id uint) (holder principal)) -> (optional position-data)
```
Returns position details for a specific holder on a specific contract.

#### get-collateral-balance
```clarity
(get-collateral-balance (account principal)) -> (response uint uint)
```
Returns available collateral balance for an account.

#### get-open-interest
```clarity
(get-open-interest (contract-id uint)) -> (optional open-interest-data)
```
Returns aggregated open interest statistics for a contract.

#### get-oracle-price
```clarity
(get-oracle-price) -> (response uint uint)
```
Returns current oracle price for carbon credits.

#### get-contract-nonce
```clarity
(get-contract-nonce) -> (response uint uint)
```
Returns total number of contracts created.

#### is-contract-expired
```clarity
(is-contract-expired (contract-id uint)) -> (response bool uint)
```
Checks if a contract has reached maturity.

#### get-contract-status
```clarity
(get-contract-status (contract-id uint)) -> (response status-data uint)
```
Returns comprehensive status including expiration, settlement, and blocks until maturity.

#### calculate-unrealized-pnl
```clarity
(calculate-unrealized-pnl (contract-id uint) (holder principal)) -> (response int uint)
```
Calculates current unrealized profit/loss for a position based on oracle price.

### Error Codes

- `u100`: ERR-NOT-AUTHORIZED - Caller lacks required permissions
- `u101`: ERR-CONTRACT-NOT-FOUND - Contract ID does not exist
- `u102`: ERR-CONTRACT-EXPIRED - Contract has reached maturity
- `u103`: ERR-CONTRACT-NOT-EXPIRED - Contract has not yet matured
- `u104`: ERR-INVALID-AMOUNT - Amount must be greater than zero
- `u105`: ERR-INVALID-PRICE - Price must be greater than zero
- `u106`: ERR-INVALID-MATURITY - Maturity period invalid
- `u107`: ERR-INSUFFICIENT-COLLATERAL - Insufficient collateral for operation
- `u108`: ERR-ALREADY-SETTLED - Contract already settled
- `u109`: ERR-POSITION-NOT-FOUND - Position does not exist
- `u110`: ERR-INVALID-POSITION-TYPE - Position type must be LONG or SHORT
- `u111`: ERR-CONTRACT-PAUSED - Contract operations are paused

## Deployment Guide

### Using Clarinet

1. Navigate to the contract directory:
```bash
cd EcoFuture_contract
```

2. Check contract syntax:
```bash
clarinet check
```

3. Run tests:
```bash
npm test
```

4. Generate deployment plan:
```bash
clarinet deployment generate --mainnet
```

5. Deploy to testnet:
```bash
clarinet deployment apply --testnet
```

6. Deploy to mainnet:
```bash
clarinet deployment apply --mainnet
```

### Configuration

Update `Clarinet.toml` for network-specific settings:

```toml
[project]
name = 'EcoFuture_contract'

[contracts.EcoFuture]
path = 'contracts/EcoFuture.clar'
clarity_version = 3
epoch = 'latest'
```

### Post-Deployment Steps

1. Verify contract deployment on Stacks explorer
2. Initialize oracle price using `update-oracle-price`
3. Test collateral deposit and withdrawal
4. Create initial test contracts
5. Monitor contract events and position activity

## Testing

### Run Unit Tests

```bash
npm test
```

### Run Tests with Coverage

```bash
npm run test:report
```

### Watch Mode for Development

```bash
npm run test:watch
```

### Test Coverage Areas

- Collateral deposit and withdrawal
- Contract creation with various parameters
- Position opening (long and short)
- Position closing (partial and full)
- PnL calculations
- Settlement mechanics
- Access control and authorization
- Error handling and edge cases

## Security Notes

### Collateralization
- All positions require 150% minimum collateralization to reduce counterparty risk
- Collateral is locked when positions are opened and released upon closing
- System does not currently implement liquidation mechanisms for undercollateralized positions

### Oracle Dependence
- Contract relies on admin-controlled oracle price feed for settlement and PnL calculations
- Oracle price manipulation could affect position valuations
- Consider implementing decentralized oracle solutions for production use

### Admin Controls
- Contract owner has privileged functions (oracle updates, settlement, pause)
- Admin key security is critical for system integrity
- Consider multi-signature wallet for production admin controls

### Known Limitations
- No automated liquidation for margin calls
- Oracle is centralized and admin-controlled
- No native token integration (STX or SIP-010 tokens)
- Collateral tracking is internal, not tied to actual token transfers
- No dispute resolution mechanism
- Settlement requires manual admin intervention

### Recommendations for Production

1. **Decentralized Oracle**: Integrate Chainlink or similar decentralized price feeds
2. **Token Integration**: Implement actual STX or stablecoin transfers for collateral
3. **Liquidation Engine**: Add automated liquidation for undercollateralized positions
4. **Multi-sig Admin**: Use multi-signature wallet for admin functions
5. **Audit**: Complete professional security audit before mainnet deployment
6. **Insurance Fund**: Implement insurance pool for extreme market scenarios
7. **Rate Limiting**: Add protection against spam attacks
8. **Emergency Procedures**: Document and test emergency response protocols

### Audit Considerations

Before production deployment, conduct thorough audits focusing on:
- Arithmetic operations and overflow protection
- Access control enforcement
- State consistency across operations
- Oracle manipulation scenarios
- Collateral management edge cases
- Settlement finality guarantees

## License

This project is provided as-is for educational and development purposes. Review and modify according to your requirements before production use.

## Contributing

Contributions are welcome. Please ensure all tests pass and follow Clarity best practices.

## Support

For issues, questions, or contributions, please open an issue in the repository.

## Disclaimer

This smart contract is provided for educational and development purposes. It has not been audited and should not be used in production without proper security review, testing, and audit by qualified professionals. Users interact with this contract at their own risk. The developers assume no liability for any losses incurred through the use of this contract.
