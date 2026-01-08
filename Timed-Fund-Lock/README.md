# Collaborative Savings & Time-Lock Protocol

A decentralized savings protocol built on the Stacks blockchain that enables users to time-lock funds with flexible unlock conditions, create collaborative savings pools with multi-member contribution tracking, and process urgent withdrawal requests through community-governed voting mechanisms.

## Overview

This smart contract provides three core functionalities:

1. **Time-Locked Funds**: Users can lock their STX tokens until a specified block height, with optional partial withdrawal capabilities.
2. **Collaborative Savings Pools**: Groups can create shared savings pools with defined targets and participant lists.
3. **Urgent Withdrawal Requests**: Community-governed emergency withdrawal mechanism with voting support.

## Features

### Time-Lock Savings
- Lock STX tokens until a specific block height
- Optional partial withdrawal configuration
- Automatic fund release when unlock height is reached
- Individual lock tracking per user

### Collaborative Savings Pools
- Create named savings pools with up to 10 participants
- Set target savings amounts
- Track accumulated contributions
- Goal achievement marking
- Participant-restricted contributions

### Urgent Withdrawal System
- Submit withdrawal requests with reasons and evidence
- Community voting mechanism
- Vote tracking and approval management
- Optional supporting evidence URLs

## Contract Functions

### Read-Only Functions

#### get-time-lock-details
```clarity
(get-time-lock-details (account-owner principal) (time-lock-id uint))
```
Retrieves details of a specific time-locked fund.

**Returns:**
- locked-amount: Amount of STX locked
- unlock-height: Block height when funds unlock
- allows-partial-withdrawal: Whether partial withdrawals are permitted

#### get-savings-pool-details
```clarity
(get-savings-pool-details (pool-id uint))
```
Retrieves details of a collaborative savings pool.

**Returns:**
- pool-name: Name of the savings pool
- participant-list: List of authorized participants
- target-amount: Target savings goal
- accumulated-amount: Current total contributions
- has-reached-goal: Whether target has been met

#### get-withdrawal-request-details
```clarity
(get-withdrawal-request-details (withdrawal-request-id uint))
```
Retrieves details of an urgent withdrawal request.

**Returns:**
- requesting-user: Principal who submitted the request
- requested-amount: Amount requested
- withdrawal-reason: Explanation for the request
- supporting-evidence-url: Optional evidence URL
- approval-vote-count: Number of approval votes
- total-vote-count: Total votes cast
- withdrawal-approved: Current approval status

### Public Functions

#### create-time-locked-fund
```clarity
(create-time-locked-fund (locked-amount uint) (unlock-height uint) (allows-partial-withdrawal bool))
```
Creates a new time-locked fund for the transaction sender.

**Parameters:**
- locked-amount: Amount of STX to lock (minimum 1)
- unlock-height: Block height when funds unlock (must be future block)
- allows-partial-withdrawal: Enable partial withdrawal capability

**Returns:** Lock ID (uint)

**Requirements:**
- locked-amount must be at least 1
- unlock-height must be greater than current block height
- Sender must have sufficient STX balance

#### release-time-locked-funds
```clarity
(release-time-locked-funds (time-lock-id uint))
```
Releases time-locked funds when unlock height is reached.

**Parameters:**
- time-lock-id: ID of the time lock to release

**Returns:** true on success

**Requirements:**
- Lock must exist for the sender
- Current block height must be >= unlock-height
- Valid lock ID

#### initialize-savings-pool
```clarity
(initialize-savings-pool (pool-name (string-utf8 50)) (participant-list (list 10 principal)) (target-amount uint))
```
Creates a new collaborative savings pool.

**Parameters:**
- pool-name: Name for the savings pool (minimum 1 character)
- participant-list: List of authorized participants (1-10 members)
- target-amount: Savings goal (minimum 1)

**Returns:** Pool ID (uint)

**Requirements:**
- pool-name must not be empty
- participant-list must contain at least one member
- target-amount must be at least 1

#### add-pool-contribution
```clarity
(add-pool-contribution (pool-id uint) (contribution-amount uint))
```
Adds a contribution to a savings pool.

**Parameters:**
- pool-id: ID of the savings pool
- contribution-amount: Amount to contribute (minimum 1)

**Returns:** true on success

**Requirements:**
- Pool must exist
- Sender must be in participant-list
- Pool goal must not already be reached
- contribution-amount must be at least 1
- Sender must have sufficient STX balance

#### mark-pool-goal-achieved
```clarity
(mark-pool-goal-achieved (pool-id uint))
```
Marks a savings pool as having reached its target goal.

**Parameters:**
- pool-id: ID of the savings pool

**Returns:** true on success

**Requirements:**
- Pool must exist
- accumulated-amount must be >= target-amount

#### authorize-pool-withdrawal
```clarity
(authorize-pool-withdrawal (pool-id uint))
```
Authorizes withdrawal from a savings pool.

**Parameters:**
- pool-id: ID of the savings pool

**Returns:** true on success

**Requirements:**
- Pool must exist

#### submit-urgent-withdrawal-request
```clarity
(submit-urgent-withdrawal-request (withdrawal-reason (string-utf8 200)) (supporting-evidence-url (optional (string-utf8 200))))
```
Submits a new urgent withdrawal request.

**Parameters:**
- withdrawal-reason: Explanation for the withdrawal (minimum 1 character)
- supporting-evidence-url: Optional URL to supporting evidence (max 200 characters)

**Returns:** Request ID (uint)

**Requirements:**
- withdrawal-reason must not be empty
- If provided, supporting-evidence-url must be <= 200 characters

#### vote-on-urgent-withdrawal
```clarity
(vote-on-urgent-withdrawal (withdrawal-request-id uint))
```
Casts a vote on an urgent withdrawal request.

**Parameters:**
- withdrawal-request-id: ID of the withdrawal request

**Returns:** true on success

**Requirements:**
- Request must exist

## Error Codes

### Time-Lock Errors (1000-1999)
- ERR-LOCK-NOT-FOUND (u1001): Time lock record not found
- ERR-UNLOCK-HEIGHT-NOT-REACHED (u1002): Current block height is below unlock height
- ERR-INVALID-AMOUNT (u1003): Amount is below minimum required
- ERR-INVALID-UNLOCK-HEIGHT (u1004): Unlock height is not in the future
- ERR-INVALID-LOCK-ID (u1005): Lock ID is invalid

### Savings Pool Errors (2000-2999)
- ERR-POOL-NOT-FOUND (u2001): Savings pool not found
- ERR-NOT-POOL-MEMBER (u2002): Sender is not in participant list
- ERR-POOL-ALREADY-COMPLETED (u2003): Pool has already reached its goal
- ERR-EMPTY-POOL-NAME (u2004): Pool name is empty
- ERR-EMPTY-PARTICIPANT-LIST (u2005): Participant list is empty
- ERR-INVALID-TARGET-AMOUNT (u2006): Target amount is below minimum
- ERR-INVALID-POOL-ID (u2007): Pool ID is invalid

### Pool Withdrawal Errors (4000-4999)
- ERR-TARGET-NOT-REACHED (u4002): Pool has not reached target amount

### Urgent Withdrawal Errors (5000-5999)
- ERR-REQUEST-NOT-FOUND (u5001): Withdrawal request not found
- ERR-EMPTY-WITHDRAWAL-REASON (u5002): Withdrawal reason is empty
- ERR-INVALID-EVIDENCE-URL (u5003): Evidence URL exceeds maximum length