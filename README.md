# AnglerBounties

A Clarity smart contract for establishing bounty systems for conservation efforts, specifically targeting the removal of invasive species through angling and hunting activities.

## Overview

The Angler Bounties contract enables authorized conservation organizations to post bounties for removing invasive species. Participants (anglers/hunters) can claim bounties by submitting proof of their conservation work, receiving rewards in the form of custom fungible tokens ($CONSERVE).

## Features

- **Custom Fungible Token**: Uses $CONSERVE tokens for all bounty rewards
- **Organization Management**: Admin-controlled registration of authorized conservation organizations
- **Bounty System**: Organizations can post, manage, and deactivate bounties
- **Proof-Based Claims**: Prevents double-claiming through URI-based proof submission
- **Secure Fund Management**: Funds are locked in contract until claimed or bounty is deactivated

## Token Economics

- **Token Symbol**: $CONSERVE
- **Total Supply**: 1,000,000 tokens (with 6 decimal places)
- **Distribution**: Contract owner mints initial supply for distribution to organizations
- **Usage**: Organizations fund bounties, participants receive rewards

## Core Functions

### Administrative Functions

#### `mint-initial-supply()`
- **Access**: Contract owner only
- **Purpose**: Mints the initial token supply (can only be called once)
- **Returns**: `(response bool uint)`

#### `register-org(org: principal)`
- **Access**: Contract owner only
- **Purpose**: Authorizes an organization to post bounties
- **Parameters**: 
  - `org`: Principal address of the organization
- **Returns**: `(response bool uint)`

#### `unregister-org(org: principal)`
- **Access**: Contract owner only
- **Purpose**: Removes authorization from an organization
- **Parameters**: 
  - `org`: Principal address of the organization
- **Returns**: `(response bool uint)`

### Bounty Management

#### `post-bounty(reward-amount: uint, target-species: string-ascii 40, details-uri: string-ascii 128)`
- **Access**: Registered organizations only
- **Purpose**: Creates a new bounty with specified reward and target species
- **Parameters**: 
  - `reward-amount`: Amount of $CONSERVE tokens to offer as reward
  - `target-species`: Name/description of the target invasive species (max 40 chars)
  - `details-uri`: URI containing detailed bounty information (max 128 chars)
- **Requirements**: Organization must have sufficient $CONSERVE balance
- **Returns**: `(response uint uint)` - Returns the new bounty ID on success

#### `claim-bounty(bounty-id: uint, proof-uri: string-ascii 128)`
- **Access**: Any user
- **Purpose**: Claims a bounty by submitting proof of conservation work
- **Parameters**: 
  - `bounty-id`: ID of the bounty to claim
  - `proof-uri`: URI linking to proof of catch/removal (max 128 chars)
- **Requirements**: 
  - Bounty must be active
  - Proof URI must not have been used before for this bounty
- **Returns**: `(response bool uint)`

#### `deactivate-bounty(bounty-id: uint)`
- **Access**: Bounty creator organization only
- **Purpose**: Deactivates a bounty and returns remaining funds to the organization
- **Parameters**: 
  - `bounty-id`: ID of the bounty to deactivate
- **Returns**: `(response bool uint)`

### Read-Only Functions

#### `get-bounty-details(bounty-id: uint)`
- **Purpose**: Retrieves complete bounty information
- **Returns**: `(optional { creator-org: principal, reward-amount: uint, target-species: string-ascii 40, is-active: bool, details-uri: string-ascii 128 })`

#### `get-claim(bounty-id: uint, proof-uri: string-ascii 128)`
- **Purpose**: Checks if a specific proof URI has been claimed for a bounty
- **Returns**: `(optional principal)` - Returns the claimant's principal if claimed

#### `get-conserve-balance(who: principal)`
- **Purpose**: Gets the $CONSERVE token balance for a given principal
- **Returns**: `uint`

#### `get-conserve-total-supply()`
- **Purpose**: Returns the total supply of $CONSERVE tokens
- **Returns**: `uint`

#### `is-org-registered(who: principal)`
- **Purpose**: Checks if a principal is a registered organization
- **Returns**: `bool`

#### `get-last-bounty-id()`
- **Purpose**: Gets the ID of the most recently created bounty
- **Returns**: `uint`

#### `get-contract-balance()`
- **Purpose**: Gets the contract's $CONSERVE token balance
- **Returns**: `uint`

#### `has-supply-been-minted()`
- **Purpose**: Checks if the initial token supply has been minted
- **Returns**: `bool`

## Error Codes

| Error Code | Constant | Description |
|------------|----------|-------------|
| u101 | `ERR_NOT_AUTHORIZED` | Caller lacks required permissions |
| u102 | `ERR_BOUNTY_NOT_FOUND` | Bounty ID does not exist |
| u103 | `ERR_BOUNTY_NOT_ACTIVE` | Bounty has been deactivated |
| u104 | `ERR_INSUFFICIENT_FUNDS` | Insufficient $CONSERVE token balance |
| u105 | `ERR_ALREADY_CLAIMED` | Proof URI already used for this bounty |
| u106 | `ERR_INVALID_URI` | Invalid or empty URI provided |
| u107 | `ERR_ORG_NOT_REGISTERED` | Organization not authorized to post bounties |
| u108 | `ERR_ZERO_AMOUNT` | Zero amount not allowed |
| u109 | `ERR_INVALID_BOUNTY_ID` | Invalid bounty ID (must be > 0) |

## Usage Flow

1. **Setup**: Contract owner mints initial supply and registers conservation organizations
2. **Bounty Creation**: Registered organizations post bounties with reward amounts and target species
3. **Conservation Work**: Anglers/hunters remove invasive species and document their efforts
4. **Claim Submission**: Participants submit proof URIs to claim bounty rewards
5. **Reward Distribution**: Contract automatically transfers $CONSERVE tokens to successful claimants
6. **Management**: Organizations can deactivate bounties if no longer needed

## Security Features

- **Access Control**: Admin functions restricted to contract owner
- **Fund Security**: Bounty funds locked in contract until claimed or bounty deactivated
- **Double-Claim Prevention**: Each proof URI can only be used once per bounty
- **Input Validation**: Comprehensive validation of all inputs
- **Supply Control**: Initial supply can only be minted once

## Development

### Requirements
- Clarinet 0.31.1 or compatible
- Stacks blockchain environment

### Testing
```bash
clarinet check
```

### Deployment
Deploy to Stacks mainnet or testnet using standard Clarity deployment procedures.

## Example Usage

```clarity
;; Register an organization (admin only)
(contract-call? .angler-bounties-ft register-org 'SP1234...CONSERVATION-ORG)

;; Organization posts a bounty
(contract-call? .angler-bounties-ft post-bounty u1000000 "Northern Pike" "https://example.com/bounty/pike-details")

;; Angler claims bounty
(contract-call? .angler-bounties-ft claim-bounty u1 "https://example.com/proof/my-catch-photo")

;; Check bounty details
(contract-call? .angler-bounties-ft get-bounty-details u1)
```

## License

This contract is provided as-is for conservation purposes. Please ensure compliance with local regulations regarding invasive species management.

## Contributing

When contributing to this project:
1. Ensure all changes pass `clarinet check` without errors or warnings
2. Add appropriate test coverage
3. Update documentation for any new features
4. Follow Clarity best practices for security and efficiency

## Support

For questions about this contract or its usage in conservation efforts, please refer to the contract documentation or submit an issue in the project repository.