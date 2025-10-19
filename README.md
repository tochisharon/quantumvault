# Quantum Vault 🔒✨

An innovative time-locked savings vault smart contract for the Stacks blockchain with quantum-inspired probabilistic rewards, compound interest simulation, and advanced delegation features.

## 🌟 Features

### Core Functionality
- **Time-Locked Vaults**: Create secure STX vaults with customizable lock periods (1-365 days)
- **Quantum-Inspired Rewards**: Probabilistic bonus multipliers (1x-2x) based on blockchain entropy
- **Multiple Vaults**: Support for up to 10 concurrent vaults per user
- **Compound Interest**: Reinvest rewards before maturity for exponential growth
- **Emergency Withdrawals**: Exit early with a 20% penalty that feeds the reward pool

### Advanced Features
- **Delegation System**: Grant temporary vault access to trusted parties
- **Granular Permissions**: Control withdrawal rights with time-based expiration
- **Comprehensive Analytics**: Track user statistics and protocol-wide metrics
- **Security First**: Multiple validation layers and overflow protection

## 📋 Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) >= 1.0.0
- [Node.js](https://nodejs.org/) >= 16.0.0 (for testing)
- Stacks wallet for mainnet deployment

## 🚀 Quick Start

### Installation

```bash
# Clone the repository
git clone https://github.com/yourusername/quantum-vault.git
cd quantum-vault

# Check contract validity
clarinet check

# Run tests
clarinet test
```

### Local Development

```bash
# Start local Clarinet console
clarinet console

# Deploy contract locally
(contract-deploy? .quantumvault)
```

## 📖 Contract Interface

### Public Functions

#### `create-vault`
Create a new time-locked vault with STX tokens.

```clarity
(create-vault (amount uint) (lock-blocks uint))
```

**Parameters:**
- `amount`: STX amount to lock (min: 1 STX, max: 1M STX)
- `lock-blocks`: Lock duration in blocks (min: ~1 day/144 blocks, max: ~365 days/52,560 blocks)

**Returns:** `(response uint uint)` - Vault ID on success

**Example:**
```clarity
;; Lock 100 STX for 30 days (~4,320 blocks)
(contract-call? .quantumvault create-vault u100000000 u4320)
```

#### `withdraw-vault`
Withdraw funds from a matured vault.

```clarity
(withdraw-vault (vault-id uint))
```

**Parameters:**
- `vault-id`: ID of the vault to withdraw

**Returns:** `(response uint uint)` - Total payout amount (principal + rewards)

#### `emergency-withdraw`
Withdraw funds before maturity with a 20% penalty.

```clarity
(emergency-withdraw (vault-id uint))
```

**Parameters:**
- `vault-id`: ID of the vault to withdraw

**Returns:** `(response uint uint)` - Withdrawn amount (80% of principal)

#### `compound-vault`
Reinvest earned rewards back into the vault.

```clarity
(compound-vault (vault-id uint))
```

**Parameters:**
- `vault-id`: ID of the vault to compound

**Returns:** `(response uint uint)` - New total amount in vault

#### `delegate-vault-access`
Grant temporary vault access to another principal.

```clarity
(delegate-vault-access (vault-id uint) (delegate principal) (can-withdraw bool) (expires-in uint))
```

**Parameters:**
- `vault-id`: ID of the vault
- `delegate`: Principal to grant access to
- `can-withdraw`: Whether delegate can withdraw funds
- `expires-in`: Blocks until delegation expires

**Returns:** `(response bool uint)`

### Read-Only Functions

#### `get-vault-info`
Get complete information about a specific vault.

```clarity
(get-vault-info (vault-id uint))
```

**Returns:** Optional vault data structure

#### `get-user-vaults`
Get list of vault IDs owned by a user.

```clarity
(get-user-vaults (user principal))
```

**Returns:** `(list 10 uint)` - List of vault IDs

#### `get-user-statistics`
Get aggregated statistics for a user.

```clarity
(get-user-statistics (user principal))
```

**Returns:** User statistics tuple

#### `get-protocol-stats`
Get protocol-wide statistics.

```clarity
(get-protocol-stats)
```

**Returns:** Global protocol metrics

#### `calculate-current-reward`
Calculate accumulated rewards for a vault at current block.

```clarity
(calculate-current-reward (vault-id uint))
```

**Returns:** `(response uint uint)` - Current reward amount

#### `estimate-reward`
Estimate potential rewards for given parameters.

```clarity
(estimate-reward (amount uint) (lock-blocks uint))
```

**Returns:** `(response uint uint)` - Estimated reward

## 🎮 Usage Examples

### Basic Vault Creation and Withdrawal

```clarity
;; Create a vault with 50 STX for 7 days
(define-data-var my-vault-id uint u0)
(var-set my-vault-id (unwrap! (create-vault u50000000 u1008) ERR))

;; Check vault info
(get-vault-info (var-get my-vault-id))

;; After maturity, withdraw funds
(withdraw-vault (var-get my-vault-id))
```

### Compound Interest Strategy

```clarity
;; Create initial vault
(define-data-var vault uint u0)
(var-set vault (unwrap! (create-vault u100000000 u8640) ERR))

;; After some time, compound the rewards
(compound-vault (var-get vault))

;; Continue earning on the increased principal
```

### Delegation for Multi-Sig

```clarity
;; Create vault and delegate to treasurer
(define-data-var treasury-vault uint u0)
(var-set treasury-vault (unwrap! (create-vault u500000000 u52560) ERR))

;; Delegate withdrawal rights to treasurer for 30 days
(delegate-vault-access 
    (var-get treasury-vault) 
    'ST2TREASURER... 
    true 
    u4320)
```

## 🔒 Security Features

- **Input Validation**: All parameters are validated against min/max constraints
- **Overflow Protection**: Safe arithmetic operations throughout
- **Authorization Checks**: Multi-level permission system
- **Reentrancy Protection**: State changes before external calls
- **Emergency Mode**: Protocol-level emergency pause capability (for future implementation)

## 📊 Reward Calculation

The reward system uses a quantum-inspired random bonus multiplier:

```
Base Reward = (amount × 5% × lock_blocks) / blocks_per_year
Quantum Bonus = 1.0x to 2.0x multiplier (pseudo-random)
Final Reward = Base Reward × Quantum Bonus
```

The quantum bonus adds an element of chance, making each vault unique and exciting!

## 🧪 Testing

Run the complete test suite:

```bash
clarinet test

# Run specific test
clarinet test tests/quantumvault_test.ts
```

### Test Coverage
- ✅ Vault creation with various parameters
- ✅ Withdrawal at maturity
- ✅ Emergency withdrawal with penalty
- ✅ Compound interest functionality
- ✅ Delegation and permission system
- ✅ Edge cases and error handling
- ✅ Protocol statistics accuracy

## 📈 Gas Optimization

The contract is optimized for minimal gas usage:
- Efficient data structures (maps instead of lists where possible)
- Batch operations minimized
- Storage writes consolidated
- Read-only functions for off-chain queries

## 🤝 Contributing

Contributions are welcome! Please:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📝 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## ⚠️ Disclaimer

This smart contract is provided as-is. While it has been carefully developed and tested, users should:
- Conduct their own security audit before mainnet deployment
- Start with small amounts when testing
- Understand the risks of DeFi protocols
- Never invest more than you can afford to lose

## 🔗 Resources

- [Stacks Documentation](https://docs.stacks.co)
- [Clarity Language Reference](https://docs.stacks.co/clarity)
- [Clarinet Documentation](https://github.com/hirosystems/clarinet)
- [STX Grant Program](https://stacks.org/grants)

## 💬 Support

For questions and support:
- Open an issue on GitHub
- Join the [Stacks Discord](https://discord.gg/stacks)
- Follow updates on Twitter [@QuantumVault](https://twitter.com)

## 🎯 Roadmap

### Phase 1 (Current)
- ✅ Core vault functionality
- ✅ Quantum reward system
- ✅ Delegation mechanism
- ✅ Emergency withdrawals

### Phase 2 (Q2 2025)
- [ ] Governance token integration
- [ ] Yield farming strategies
- [ ] Cross-chain bridges
- [ ] Advanced analytics dashboard

### Phase 3 (Q3 2025)
- [ ] Mobile app integration
- [ ] Institutional features
- [ ] Insurance fund
- [ ] DAO governance

---

**Built with ❤️ for the Stacks ecosystem**
