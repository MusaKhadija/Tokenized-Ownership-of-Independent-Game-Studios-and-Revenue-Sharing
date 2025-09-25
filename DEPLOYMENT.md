# Deployment and Testing Guide

## Development Environment Setup

### Prerequisites

Before you begin, ensure you have the following installed on your system:

1. **Node.js** (v16 or higher)
2. **npm** or **yarn** package manager
3. **Git** for version control
4. **Clarinet CLI** for Stacks smart contract development

### Installation Steps

#### 1. Install Node.js and npm

**Windows:**
```powershell
# Using winget (Windows Package Manager)
winget install OpenJS.NodeJS

# Or download from https://nodejs.org/
```

**macOS:**
```bash
# Using Homebrew
brew install node

# Or download from https://nodejs.org/
```

**Linux (Ubuntu/Debian):**
```bash
# Using NodeSource repository
curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
sudo apt-get install -y nodejs
```

#### 2. Install Clarinet CLI

**Using npm:**
```bash
npm install -g @hirosystems/clarinet-cli
```

**Using Homebrew (macOS):**
```bash
brew install clarinet
```

**Using winget (Windows):**
```powershell
winget install hirosystems.clarinet
```

#### 3. Verify Installation

```bash
# Check Node.js version
node --version

# Check npm version
npm --version

# Check Clarinet version
clarinet --version
```

Expected output should show versions similar to:
- Node.js: v18.x.x or higher
- npm: v8.x.x or higher
- Clarinet: v1.x.x or higher

### Project Setup

#### 1. Clone the Repository

```bash
git clone https://github.com/your-org/tokenized-game-studios.git
cd tokenized-game-studios
```

#### 2. Install Project Dependencies

```bash
npm install
```

#### 3. Verify Project Structure

Your project should have the following structure:
```
tokenized-game-studios/
├── Clarinet.toml
├── package.json
├── README.md
├── contracts/
│   ├── studio-registry.clar
│   ├── ownership-token.clar
│   ├── revenue-distribution.clar
│   ├── governance.clar
│   ├── compliance.clar
│   └── sip-010-trait.clar
├── tests/
│   ├── studio-registry_test.clar
│   ├── ownership-token_test.clar
│   ├── revenue-distribution_test.clar
│   ├── governance_test.clar
│   ├── compliance_test.clar
│   └── integration_test.clar
└── settings/
    ├── Devnet.toml
    ├── Testnet.toml
    └── Mainnet.toml
```

## Contract Development Workflow

### 1. Syntax Checking

Always check your contracts for syntax errors before testing:

```bash
# Check all contracts
clarinet check

# Check specific contract
clarinet check contracts/studio-registry.clar
```

### 2. Running Tests

#### Individual Contract Tests

```bash
# Test studio registry
clarinet console --file tests/studio-registry_test.clar

# Test ownership token
clarinet console --file tests/ownership-token_test.clar

# Test revenue distribution
clarinet console --file tests/revenue-distribution_test.clar

# Test governance
clarinet console --file tests/governance_test.clar

# Test compliance
clarinet console --file tests/compliance_test.clar
```

#### Integration Tests

```bash
# Run complete integration test
clarinet console --file tests/integration_test.clar
```

#### Interactive Testing

Launch interactive console for manual testing:

```bash
# Start console
clarinet console

# In the console, you can interact with contracts:
(contract-call? .studio-registry register-studio "Test Studio" u1000000 none)
(contract-call? .ownership-token get-total-supply)
```

### 3. Unit Testing with JavaScript/TypeScript

#### Install Testing Dependencies

```bash
npm install --save-dev @hirosystems/clarinet-sdk @stacks/transactions mocha chai
```

#### Create Test Files

Create `tests/unit/` directory for JavaScript tests:

```bash
mkdir -p tests/unit
```

Example test file `tests/unit/studio-registry.test.js`:

```javascript
import { describe, it, beforeEach } from 'mocha';
import { expect } from 'chai';
import { Clarinet, Tx, Chain, Account, types } from '@hirosystems/clarinet-sdk';

describe('Studio Registry Contract', () => {
  let deployer, wallet1, wallet2;
  let chain;

  beforeEach(() => {
    const accounts = Clarinet.getAccounts();
    deployer = accounts[0];
    wallet1 = accounts[1];
    wallet2 = accounts[2];
    chain = new Chain();
  });

  it('should register a new studio', () => {
    const registerTx = Tx.contractCall('studio-registry', 'register-studio', [
      types.ascii('Test Studio'),
      types.uint(1000000),
      types.none()
    ], deployer.address);

    const block = chain.mineBlock([registerTx]);
    expect(block.receipts).to.have.length(1);
    expect(block.receipts[0].result).to.match(/\(ok u1\)/);
  });
});
```

#### Run JavaScript Tests

```bash
npm test
```

## Network Configuration

### Devnet (Local Development)

The devnet runs locally and is perfect for rapid development and testing.

#### Start Local Devnet

```bash
# Start local blockchain
clarinet devnet start

# In another terminal, deploy contracts
clarinet devnet deploy
```

#### Configuration (`settings/Devnet.toml`)

```toml
[network]
name = "devnet"
deployment_fee_rate = 10

[accounts.deployer]
mnemonic = "your-test-mnemonic-here"
balance = 100_000_000_000_000

[accounts.wallet_1]
mnemonic = "another-test-mnemonic-here"
balance = 100_000_000_000_000

[[network.accounts]]
name = "deployer"
address = "ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM"
balance = 100_000_000_000_000

[[network.accounts]]
name = "wallet_1"
address = "ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5"
balance = 100_000_000_000_000
```

### Testnet Deployment

#### Prerequisites for Testnet

1. **Get Testnet STX Tokens**:
   - Visit [Stacks Faucet](https://explorer.stacks.co/sandbox/faucet)
   - Enter your testnet address
   - Request testnet STX tokens

2. **Configure Testnet Settings** (`settings/Testnet.toml`):

```toml
[network]
name = "testnet"
node_rpc_address = "https://stacks-node-api.testnet.stacks.co"

[accounts.deployer]
mnemonic = "your-testnet-mnemonic-here"
derivation = "m/44'/5757'/0'/0/0"

# Testnet deployment costs
[repl.analysis]
costs_version = 2
cost_analysis_enabled = true
```

#### Deploy to Testnet

```bash
# Check network configuration
clarinet network check

# Deploy all contracts to testnet
clarinet deploy --network testnet

# Deploy specific contract
clarinet deploy --contract studio-registry --network testnet
```

#### Verify Testnet Deployment

```bash
# Check deployment status
clarinet network status --network testnet

# Verify contracts on explorer
# Visit: https://explorer.stacks.co/?chain=testnet
```

### Mainnet Deployment

⚠️ **IMPORTANT**: Mainnet deployment requires real STX tokens and incurs actual costs. Ensure thorough testing on testnet first.

#### Prerequisites for Mainnet

1. **Security Audit**: Complete third-party security audit
2. **Mainnet STX**: Acquire sufficient STX for deployment costs
3. **Backup Strategy**: Secure backup of deployment keys

#### Mainnet Configuration (`settings/Mainnet.toml`)

```toml
[network]
name = "mainnet"
node_rpc_address = "https://stacks-node-api.mainnet.stacks.co"

[accounts.deployer]
mnemonic = "your-mainnet-mnemonic-here"
derivation = "m/44'/5757'/0'/0/0"

# Mainnet deployment settings
[repl.analysis]
costs_version = 2
cost_analysis_enabled = true
```

#### Deploy to Mainnet

```bash
# Final checks before mainnet deployment
clarinet check
npm run test
clarinet analyze

# Deploy to mainnet (be absolutely certain!)
clarinet deploy --network mainnet

# Verify mainnet deployment
# Visit: https://explorer.stacks.co/?chain=mainnet
```

## Testing Strategies

### 1. Unit Testing

Focus on individual functions and edge cases:

```clarity
;; Example unit test for studio registration
(define-test studio-registration-success
  (let
    ((result (contract-call? .studio-registry register-studio "Test" u1000000 none)))
    (asserts! (is-ok result) (err "Registration should succeed"))
    (asserts! (is-eq (unwrap-panic result) u1) (err "Should return studio ID 1"))
  )
)
```

### 2. Integration Testing

Test contract interactions and workflows:

```clarity
;; Example integration test
(define-test complete-tokenization-workflow
  (begin
    ;; Register studio
    (unwrap-panic (contract-call? .studio-registry register-studio "Studio" u1000000 none))
    ;; Mint tokens
    (unwrap-panic (contract-call? .ownership-token mint u1000000 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM))
    ;; Verify integration
    (asserts! (is-eq (unwrap-panic (contract-call? .ownership-token get-total-supply)) u1000000) (err "Supply mismatch"))
  )
)
```

### 3. Security Testing

Test access controls and error conditions:

```clarity
;; Example security test
(define-test unauthorized-access-denied
  (let
    ((unauthorized-mint (contract-call? .ownership-token mint u1000 'ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5)))
    (asserts! (is-err unauthorized-mint) (err "Unauthorized mint should fail"))
  )
)
```

### 4. Performance Testing

Monitor gas costs and execution limits:

```bash
# Analyze contract costs
clarinet analyze

# Profile specific functions
clarinet profile --function register-studio
```

### 5. Load Testing

Test with high transaction volumes:

```bash
# Generate multiple transactions
for i in {1..100}; do
  clarinet console -e "(contract-call? .studio-registry register-studio \"Studio${i}\" u1000000 none)"
done
```

## Continuous Integration Setup

### GitHub Actions Workflow

Create `.github/workflows/test.yml`:

```yaml
name: Smart Contract Tests

on:
  push:
    branches: [ main, develop ]
  pull_request:
    branches: [ main ]

jobs:
  test:
    runs-on: ubuntu-latest
    
    steps:
    - uses: actions/checkout@v3
    
    - name: Setup Node.js
      uses: actions/setup-node@v3
      with:
        node-version: '18'
        
    - name: Install dependencies
      run: npm ci
      
    - name: Install Clarinet
      run: npm install -g @hirosystems/clarinet-cli
      
    - name: Check contract syntax
      run: clarinet check
      
    - name: Run tests
      run: npm test
      
    - name: Analyze contracts
      run: clarinet analyze
```

### Pre-commit Hooks

Install pre-commit hooks to ensure code quality:

```bash
npm install --save-dev husky lint-staged

# Add to package.json
{
  "husky": {
    "hooks": {
      "pre-commit": "lint-staged"
    }
  },
  "lint-staged": {
    "*.clar": ["clarinet check"]
  }
}
```

## Monitoring and Maintenance

### Contract Monitoring

1. **Transaction Monitoring**: Track contract interactions
2. **Error Monitoring**: Monitor failed transactions
3. **Performance Monitoring**: Track gas usage trends

### Upgrade Strategy

1. **Version Control**: Tag contract versions
2. **Migration Scripts**: Prepare data migration scripts
3. **Backwards Compatibility**: Maintain API compatibility
4. **Gradual Rollout**: Phase new features gradually

### Backup and Recovery

1. **State Backup**: Regular blockchain state snapshots
2. **Key Management**: Secure key storage and rotation
3. **Disaster Recovery**: Documented recovery procedures

## Troubleshooting

### Common Issues

#### Contract Check Fails

```bash
# Issue: Syntax errors in contracts
# Solution: Check error messages and fix syntax
clarinet check --verbose
```

#### Test Failures

```bash
# Issue: Tests fail unexpectedly
# Solution: Run individual tests to isolate issues
clarinet console --file tests/specific_test.clar
```

#### Deployment Failures

```bash
# Issue: Deployment fails on testnet/mainnet
# Solution: Check network status and account balance
clarinet network status
```

#### Out of Gas Errors

```bash
# Issue: Transactions fail due to gas limits
# Solution: Optimize contract functions or increase gas
clarinet analyze --contract problematic-contract
```

### Getting Help

1. **Stacks Documentation**: https://docs.stacks.co/
2. **Discord Community**: https://stacks.chat/
3. **GitHub Issues**: Report bugs and feature requests
4. **Stack Overflow**: Tag questions with `stacks` and `clarity`

## Security Best Practices

### 1. Code Review Process

- All contracts must be reviewed by at least 2 developers
- Security-focused code review checklist
- Automated security scanning tools

### 2. Access Control

```clarity
;; Example: Proper access control
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))

(define-public (admin-function)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    ;; Admin logic here
    (ok true)
  )
)
```

### 3. Input Validation

```clarity
;; Example: Input validation
(define-public (safe-function (amount uint))
  (begin
    (asserts! (> amount u0) (err u101))
    (asserts! (<= amount u1000000) (err u102))
    ;; Function logic here
    (ok true)
  )
)
```

### 4. Error Handling

```clarity
;; Example: Proper error handling
(define-public (safe-transfer (amount uint) (recipient principal))
  (match (contract-call? .token-contract transfer amount tx-sender recipient none)
    success (ok success)
    error (err error)
  )
)
```

### 5. Testing Edge Cases

- Test with zero values
- Test with maximum values
- Test with invalid inputs
- Test concurrent transactions

This comprehensive guide provides everything needed to develop, test, and deploy the tokenized ownership system safely and effectively.