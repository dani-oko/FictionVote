# FictionVote

Interactive fiction voting platform for creative writing development enabling reader participation in narrative choices and chapter prioritization through token-weighted voting.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

FictionVote is a decentralized platform built on the Stacks blockchain that revolutionizes interactive fiction by allowing readers to participate in the creative process. Authors can create stories and chapters, then open voting sessions where readers use token-weighted votes to influence narrative direction and prioritize which chapters get written next.

The platform introduces a governance token (`fiction-vote-token`) that users purchase with STX. These tokens grant voting power, enabling a democratic yet weighted approach to collaborative storytelling where more invested readers have greater influence over story outcomes.

## Features

### Story Management
- Create and manage interactive fiction stories with metadata
- Toggle story active/inactive status
- Track total chapters per story
- Author-only controls for story modifications

### Chapter System
- Create chapters linked to parent stories
- Store chapter content via IPFS-compatible content hashes (32-byte buffer)
- Track chapter priority through community voting
- Active/inactive status management

### Token-Weighted Voting
- Purchase governance tokens with STX (default: 1 STX per token)
- Token-weighted voting ensures stakeholder alignment
- Tokens are locked during active voting sessions
- Automatic token unlocking after session finalization

### Narrative Choice Voting
- Create voting sessions with up to 10 options
- Block-based voting duration
- Automatic winner determination
- Prevents double-voting within sessions

### Chapter Prioritization
- Vote on which chapters should be written next
- Priority votes accumulate on chapters
- Helps authors understand reader preferences

## Technical Specifications

| Specification | Value |
|---------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Token Standard | SIP-010 Fungible Token |
| Default Token Price | 1,000,000 microSTX (1 STX) |
| Max Vote Options | 10 per session |
| Max Title Length | 100 ASCII characters |
| Max Description Length | 500 ASCII characters |
| Max Question Length | 200 ASCII characters |

### Data Structures

**Stories**
- `author`: Principal address of the creator
- `title`: Story title (max 100 chars)
- `description`: Story description (max 500 chars)
- `is-active`: Boolean status flag
- `created-at`: Block height at creation
- `total-chapters`: Count of chapters

**Chapters**
- `story-id`: Parent story reference
- `author`: Principal address
- `title`: Chapter title (max 100 chars)
- `content-hash`: 32-byte hash (e.g., IPFS CID)
- `is-active`: Boolean status flag
- `created-at`: Block height
- `priority-votes`: Accumulated priority votes

**Voting Sessions**
- `story-id`: Associated story
- `chapter-id`: Associated chapter
- `creator`: Session creator principal
- `question`: Voting question (max 200 chars)
- `option-count`: Number of options
- `start-block`: Voting start block
- `end-block`: Voting end block
- `is-finalized`: Completion status
- `winning-option`: Winner after finalization

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Operation restricted to owner |
| u101 | err-not-found | Resource not found |
| u102 | err-already-exists | Resource already exists |
| u103 | err-voting-closed | Voting session is closed |
| u104 | err-already-voted | User has already voted |
| u105 | err-invalid-option | Invalid vote option |
| u106 | err-insufficient-tokens | Not enough tokens |
| u107 | err-story-not-active | Story is inactive |
| u108 | err-chapter-not-active | Chapter is inactive |
| u109 | err-invalid-input | Invalid input parameter |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (for deployment)
- Node.js v16+ (for testing)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/FictionVote.git
cd FictionVote
```

2. Install Clarinet dependencies:
```bash
cd FictionVote_contract
clarinet check
```

3. Run the test suite:
```bash
clarinet test
```

4. Start a local development console:
```bash
clarinet console
```

## Usage Examples

### Purchasing Voting Tokens

```clarity
;; Purchase 100 voting tokens (costs 100 STX)
(contract-call? .FictionVote purchase-tokens u100)
```

### Creating a Story

```clarity
;; Create a new story
(contract-call? .FictionVote create-story
    "The Dragon's Choice"
    "An epic fantasy where readers decide the hero's fate"
)
;; Returns: (ok u1) - the new story ID
```

### Creating a Chapter

```clarity
;; Create a chapter for story ID 1
;; content-hash should be a 32-byte hash of your content (e.g., IPFS CID)
(contract-call? .FictionVote create-chapter
    u1
    "Chapter 1: The Beginning"
    0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef
)
;; Returns: (ok u1) - the new chapter ID
```

### Creating a Voting Session

```clarity
;; Create a voting session for narrative choice
;; Duration: 144 blocks (approximately 24 hours)
(contract-call? .FictionVote create-voting-session
    u1  ;; story-id
    u1  ;; chapter-id
    "Should the hero enter the dark forest or take the mountain path?"
    (list "Enter the dark forest" "Take the mountain path" "Wait until dawn")
    u144  ;; duration in blocks
)
;; Returns: (ok u1) - the new vote ID
```

### Casting a Vote

```clarity
;; Vote for option 0 with 50 tokens
(contract-call? .FictionVote cast-vote
    u1   ;; vote-id
    u0   ;; option-id (0-indexed)
    u50  ;; token amount
)
```

### Voting for Chapter Priority

```clarity
;; Vote for chapter 2 to be prioritized with 25 tokens
(contract-call? .FictionVote vote-chapter-priority u2 u25)
```

### Finalizing a Voting Session

```clarity
;; Finalize voting and determine winner (after end-block)
(contract-call? .FictionVote finalize-voting-session u1)
;; Returns: (ok u0) - the winning option ID
```

### Unlocking Tokens

```clarity
;; Unlock tokens after voting session is finalized
(contract-call? .FictionVote unlock-tokens u1)
```

### Reading Contract State

```clarity
;; Get story details
(contract-call? .FictionVote get-story u1)

;; Get chapter details
(contract-call? .FictionVote get-chapter u1)

;; Get voting session details
(contract-call? .FictionVote get-voting-session u1)

;; Get user's available voting power
(contract-call? .FictionVote get-available-voting-power tx-sender)

;; Check if voting is active
(contract-call? .FictionVote is-voting-active u1)

;; Get token price
(contract-call? .FictionVote get-token-price)

;; Get total stories/chapters/sessions
(contract-call? .FictionVote get-total-stories)
(contract-call? .FictionVote get-total-chapters)
(contract-call? .FictionVote get-total-voting-sessions)
```

## Contract Functions

### Public Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `purchase-tokens` | `amount: uint` | Purchase voting tokens with STX |
| `create-story` | `title: string-ascii, description: string-ascii` | Create a new story |
| `create-chapter` | `story-id: uint, title: string-ascii, content-hash: buff` | Add a chapter to a story |
| `create-voting-session` | `story-id: uint, chapter-id: uint, question: string-ascii, options: list, duration-blocks: uint` | Create a narrative choice vote |
| `cast-vote` | `vote-id: uint, option-id: uint, token-amount: uint` | Cast a token-weighted vote |
| `vote-chapter-priority` | `chapter-id: uint, token-amount: uint` | Vote for chapter prioritization |
| `finalize-voting-session` | `vote-id: uint` | End voting and determine winner |
| `unlock-tokens` | `vote-id: uint` | Reclaim tokens after finalization |
| `toggle-story-status` | `story-id: uint` | Toggle story active status |
| `set-token-price` | `new-price: uint` | Update token price (owner only) |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-story` | `story-id: uint` | Story details or none |
| `get-chapter` | `chapter-id: uint` | Chapter details or none |
| `get-voting-session` | `vote-id: uint` | Voting session details or none |
| `get-vote-option` | `vote-id: uint, option-id: uint` | Vote option details |
| `get-user-vote` | `vote-id: uint, voter: principal` | User's vote on a session |
| `get-user-voting-power` | `user: principal` | Total and locked tokens |
| `get-available-voting-power` | `user: principal` | Available (unlocked) tokens |
| `get-chapter-priority-vote` | `chapter-id: uint, voter: principal` | User's priority vote |
| `get-token-price` | - | Current token price in microSTX |
| `get-total-stories` | - | Total stories created |
| `get-total-chapters` | - | Total chapters created |
| `get-total-voting-sessions` | - | Total voting sessions created |
| `is-voting-active` | `vote-id: uint` | Whether voting is currently active |
| `get-token-balance` | `user: principal` | User's FT token balance |

## Deployment Guide

### Testnet Deployment

1. Configure your Stacks wallet and ensure you have testnet STX:
```bash
stx make_keychain -t > keychain.json
```

2. Fund your testnet address from the [Stacks Testnet Faucet](https://explorer.stacks.co/sandbox/faucet?chain=testnet)

3. Deploy the contract:
```bash
cd FictionVote_contract
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Ensure you have sufficient STX for deployment fees

2. Review the contract thoroughly and consider a security audit

3. Deploy using Clarinet:
```bash
clarinet deployments apply --mainnet
```

4. Verify deployment on the [Stacks Explorer](https://explorer.stacks.co/)

### Post-Deployment

1. The deploying address becomes the `contract-owner`
2. Set initial token price if different from default (1 STX)
3. Consider creating an initial story to verify functionality
4. Monitor contract interactions via the Stacks Explorer

## Security Notes

### Access Controls
- Only story authors can create chapters for their stories
- Only story authors can create voting sessions
- Only the contract owner can modify token pricing
- Story status can only be toggled by the original author

### Token Security
- Tokens are locked when used for voting to prevent double-voting
- Locked tokens can only be unlocked after voting session finalization
- Token purchases require equivalent STX transfer to contract owner

### Voting Integrity
- Each user can only vote once per voting session
- Each user can only vote once per chapter priority
- Votes cannot be changed after submission
- Voting sessions have defined start and end blocks

### Recommendations
- Store content off-chain (IPFS) and only hash on-chain
- Implement proper key management for author accounts
- Consider implementing a timelock for admin functions
- Monitor for unusual voting patterns
- Regular security audits recommended before mainnet deployment

### Known Limitations
- Maximum 10 vote options per session
- Tokens locked in priority votes do not have an unlock mechanism (by design)
- Winner determination uses first-highest-wins in case of ties
- No delegation of voting power
- No vote changes or withdrawals once cast

## Contributing

Contributions are welcome. Please submit pull requests with:
- Clear description of changes
- Updated tests covering new functionality
- Documentation updates as needed

## License

This project is licensed under the MIT License. See LICENSE file for details.

---

Built with Clarity on Stacks
