# BTCRecovery

BTCRecovery is a decentralized cross-chain AMM liquidity pool with integrated Bitcoin wallet recovery features built on the Stacks blockchain. This innovative smart contract combines traditional automated market maker functionality for STX/BTC trading pairs with enhanced security mechanisms for Bitcoin wallet recovery.

## Features

### Automated Market Maker (AMM)
- **STX/BTC Liquidity Pool**: Constant product formula (x * y = k) for fair price discovery
- **Liquidity Provision**: Add/remove liquidity with LP token rewards
- **Token Swapping**: Bidirectional swaps between STX and BTC
- **Fee Collection**: 0.3% trading fee distributed to liquidity providers
- **Slippage Protection**: Minimum output guarantees for all trades

### Bitcoin Wallet Recovery System
- **Wallet Registration**: Register Bitcoin addresses with recovery keys
- **Recovery Requests**: Secure recovery process for lost wallet access
- **Time-based Expiry**: Recovery keys expire after 24 hours (144 blocks)
- **Administrative Verification**: Owner-controlled verification system
- **Recovery Tracking**: Complete audit trail of recovery attempts

### Analytics & Transparency
- **Swap History**: Complete transaction history with timestamps
- **Pool Analytics**: Real-time pool state and liquidity metrics
- **User Balances**: Individual LP token balance tracking

## Technical Specifications

- **Blockchain**: Stacks (Layer 1 Bitcoin)
- **Language**: Clarity Smart Contract Language
- **Version**: 1.0.0
- **Clarity Version**: 2
- **Epoch**: 2.5

### Contract Architecture

```
BTCRecovery.clar
├── AMM Functions
│   ├── initialize-pool
│   ├── add-liquidity
│   ├── remove-liquidity
│   ├── swap-stx-for-btc
│   └── swap-btc-for-stx
├── Recovery Functions
│   ├── register-wallet-recovery
│   ├── request-wallet-recovery
│   └── verify-wallet-recovery
└── Read-Only Functions
    ├── get-pool-info
    ├── get-lp-balance
    ├── get-wallet-recovery
    └── get-swap-history
```

### Key Constants

- **Recovery Timeout**: 144 blocks (~24 hours)
- **Minimum Liquidity**: 1,000 units
- **Trading Fee**: 0.3% (30/10000)
- **Minimum LP Tokens**: Dynamic based on pool ratio

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0+
- [Node.js](https://nodejs.org/) v18+
- [Stacks CLI](https://docs.stacks.co/stacks-101/command-line-interface)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd BTCRecovery
```

2. Install dependencies:
```bash
cd BTCRecovery_contract
npm install
```

3. Run tests:
```bash
npm test
```

4. Run tests with coverage:
```bash
npm run test:report
```

5. Watch mode for development:
```bash
npm run test:watch
```

## Usage Examples

### Initialize Liquidity Pool

```clarity
;; Initialize pool with initial STX and BTC amounts (owner only)
(contract-call? .BTCRecovery initialize-pool u1000000 u100000)
```

### Add Liquidity

```clarity
;; Add liquidity to receive LP tokens
(contract-call? .BTCRecovery add-liquidity
  u500000   ;; STX amount
  u50000    ;; BTC amount
  u1000)    ;; minimum LP tokens expected
```

### Remove Liquidity

```clarity
;; Remove liquidity by burning LP tokens
(contract-call? .BTCRecovery remove-liquidity
  u1000     ;; LP tokens to burn
  u400000   ;; minimum STX expected
  u40000)   ;; minimum BTC expected
```

### Token Swaps

```clarity
;; Swap STX for BTC
(contract-call? .BTCRecovery swap-stx-for-btc
  u100000   ;; STX amount to swap
  u9500)    ;; minimum BTC expected

;; Swap BTC for STX
(contract-call? .BTCRecovery swap-btc-for-stx
  u10000    ;; BTC amount to swap
  u95000)   ;; minimum STX expected
```

### Bitcoin Wallet Recovery

```clarity
;; Register a Bitcoin wallet for recovery
(contract-call? .BTCRecovery register-wallet-recovery
  "1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa"  ;; Bitcoin address
  0x02f9308a019258c31049344f85f89d5229b531c845836f99b08601f113bce036f9388) ;; Recovery key

;; Request wallet recovery
(contract-call? .BTCRecovery request-wallet-recovery
  "1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa")

;; Verify recovery (owner only)
(contract-call? .BTCRecovery verify-wallet-recovery
  "1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa"
  0x304502210099e021772830207a3c90ce6a292d...a49e1ab) ;; Signature
```

## Contract Functions Documentation

### Public Functions

#### Pool Management

**`initialize-pool(initial-stx: uint, initial-btc: uint)`**
- Initializes the liquidity pool with initial reserves
- Only callable by contract owner
- Sets up initial LP token supply using geometric mean
- Returns: `(ok true)` on success

**`add-liquidity(stx-amount: uint, btc-amount: uint, min-lp-tokens: uint)`**
- Adds liquidity to the pool in proportion to current reserves
- Mints LP tokens based on proportional contribution
- Includes slippage protection via minimum LP tokens
- Returns: `(ok lp-tokens-minted)`

**`remove-liquidity(lp-tokens: uint, min-stx: uint, min-btc: uint)`**
- Burns LP tokens to withdraw proportional STX and BTC
- Includes slippage protection for both assets
- Returns: `(ok {stx-amount: uint, btc-amount: uint})`

#### Trading Functions

**`swap-stx-for-btc(stx-amount: uint, min-btc-out: uint)`**
- Swaps STX for BTC using constant product formula
- Applies 0.3% trading fee
- Includes slippage protection
- Records swap in history
- Returns: `(ok btc-amount-out)`

**`swap-btc-for-stx(btc-amount: uint, min-stx-out: uint)`**
- Swaps BTC for STX using constant product formula
- Applies 0.3% trading fee
- Includes slippage protection
- Records swap in history
- Returns: `(ok stx-amount-out)`

#### Recovery Functions

**`register-wallet-recovery(btc-address: string-ascii, recovery-key: buff)`**
- Registers a Bitcoin wallet for recovery with a recovery key
- Sets expiry timeout (24 hours from registration)
- Prevents duplicate registrations
- Returns: `(ok true)`

**`request-wallet-recovery(btc-address: string-ascii)`**
- Initiates recovery process for a registered wallet
- Only callable by original wallet owner
- Creates recovery request with unique ID
- Returns: `(ok request-id)`

**`verify-wallet-recovery(btc-address: string-ascii, signature: buff)`**
- Verifies and approves a wallet recovery (owner only)
- Marks wallet as verified for recovery
- Returns: `(ok true)`

### Read-Only Functions

**`get-pool-info()`**
- Returns current pool state: STX balance, BTC balance, total LP tokens, initialization status

**`get-lp-balance(user: principal)`**
- Returns LP token balance for specified user

**`get-btc-out(stx-in: uint, stx-reserve: uint, btc-reserve: uint)`**
- Calculates BTC output for given STX input (before fees)

**`get-stx-out(btc-in: uint, btc-reserve: uint, stx-reserve: uint)`**
- Calculates STX output for given BTC input (before fees)

**`get-wallet-recovery(btc-address: string-ascii)`**
- Returns recovery information for a Bitcoin address

**`get-recovery-request(request-id: uint)`**
- Returns details of a specific recovery request

**`get-swap-history(tx-id: uint)`**
- Returns historical swap transaction details

## Deployment Guide

### Testnet Deployment

1. Configure testnet settings:
```bash
clarinet console --testnet
```

2. Deploy contract:
```clarity
::deploy_contract BTCRecovery ./contracts/BTCRecovery.clar
```

3. Initialize the pool:
```clarity
(contract-call? .BTCRecovery initialize-pool u1000000 u100000)
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployment generate --mainnet
clarinet deployment apply --mainnet
```

3. Initialize with production values:
```clarity
(contract-call? .BTCRecovery initialize-pool u10000000000 u1000000)
```

## Security Notes

### AMM Security
- **Constant Product Formula**: Uses proven x*y=k model for price stability
- **Slippage Protection**: All trades include minimum output requirements
- **Fee Protection**: Trading fees prevent value extraction attacks
- **LP Token Protection**: Proportional withdrawals prevent liquidity attacks

### Recovery Security
- **Time-based Expiry**: Recovery keys automatically expire after 24 hours
- **Owner Verification**: Administrative control over recovery approval
- **Single Use**: Recovery keys can only be used once per registration
- **Audit Trail**: Complete history of all recovery attempts

### Access Control
- **Owner Functions**: Pool initialization and recovery verification restricted to contract owner
- **User Functions**: Liquidity and trading functions available to all users
- **Recovery Functions**: Wallet recovery only available to registered wallet owners

### Known Limitations
- **Cross-chain Bridging**: Contract assumes external bridging mechanism for actual BTC transfers
- **Oracle Dependencies**: No integrated price oracles; relies on market-driven pricing
- **Recovery Verification**: Manual verification process for wallet recovery
- **Scalability**: On-chain storage may become expensive with high usage

### Best Practices
- Always use slippage protection in production
- Verify recovery keys before registration
- Monitor pool ratios for optimal liquidity provision
- Use appropriate gas limits for complex transactions
- Test thoroughly on testnet before mainnet deployment

## Testing

The project includes comprehensive test coverage using Vitest and Clarinet SDK:

```bash
# Run all tests
npm test

# Run tests with coverage and cost analysis
npm run test:report

# Watch mode for development
npm run test:watch
```

Tests cover:
- Pool initialization and state management
- Liquidity provision and withdrawal
- Token swap mechanics and pricing
- Wallet recovery workflows
- Error handling and edge cases
- Access control and authorization

## Contributing

1. Fork the repository
2. Create a feature branch
3. Add comprehensive tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with detailed description

## License

This project is licensed under the ISC License.

## Support

For questions, issues, or contributions, please refer to the project repository or contact the development team.