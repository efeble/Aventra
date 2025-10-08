# Aventra Smart Contract

A decentralized adventure quest and bounty system built on the Stacks blockchain using Clarity smart contracts.

## Overview

Aventra is a blockchain-based quest management system that enables quest-givers to post bounties and adventurers to accept, complete, and collect rewards for quests. The system tracks progress, maintains adventurer profiles, and creates a glory ranking system based on completed quests.

## Features

- **Quest Creation**: Post quests with custom objectives, bounties, and lore
- **Quest Acceptance**: Adventurers can accept available quests
- **Progress Tracking**: Report incremental progress on quest objectives
- **Bounty Collection**: Collect STX rewards upon quest completion
- **Adventurer Profiles**: Track quests accepted, completed, and gold earned
- **Glory Rankings**: Competitive ranking system based on quest completions
- **Realm Registry**: Organize quests by fantasy realms or categories

## Contract Structure

### Constants

- `GUILD_MASTER`: Contract deployer address
- Error codes (100-107) for various failure scenarios

### Data Variables

- `quest-counter`: Tracks total quests created
- `total-bounties-paid`: Cumulative bounties distributed

### Data Maps

#### quests
Stores quest details including giver, name, lore, objectives, bounty amount, realm, and availability status.

#### adventurer-quests
Tracks individual adventurer progress on each quest, including steps completed and bounty collection status.

#### adventurer-profiles
Maintains adventurer statistics: quests accepted/completed, gold earned, and registration time.

#### glory-rankings
Competitive leaderboard tracking glory points and standings.

#### realm-registry
Organizes quests by realm categories.

## Public Functions

### post-quest
Creates a new quest and locks the bounty in the contract.

**Parameters:**
- `name` (string-ascii 100): Quest title
- `lore` (string-ascii 500): Quest description/backstory
- `objective-count` (uint): Number of objectives to complete
- `bounty-gold` (uint): STX reward amount
- `realm` (string-ascii 50): Quest realm/category

**Returns:** Quest ID

**Requirements:**
- Objective count must be greater than 0
- Bounty must be greater than 0
- Caller must have sufficient STX to cover bounty

### accept-quest
Allows an adventurer to accept an available quest.

**Parameters:**
- `quest-id` (uint): ID of the quest to accept

**Returns:** Success boolean

**Requirements:**
- Quest must exist and be available
- Adventurer cannot have already accepted the quest

### report-progress
Report completion of quest objectives.

**Parameters:**
- `quest-id` (uint): ID of the quest
- `steps-taken` (uint): Number of objectives completed in this report

**Returns:** Total steps completed

**Requirements:**
- Quest must be accepted by caller
- Quest must not be already finished
- Steps taken must be greater than 0

**Auto-completion:** Quest automatically marks as complete when steps >= objective count

### collect-bounty
Claim the STX bounty for a completed quest.

**Parameters:**
- `quest-id` (uint): ID of the completed quest

**Returns:** Bounty amount collected

**Requirements:**
- Quest must be finished
- Bounty must not have been collected already
- Caller must be the adventurer who completed the quest

### close-quest
Marks a quest as unavailable (quest-giver only).

**Parameters:**
- `quest-id` (uint): ID of the quest to close

**Returns:** Success boolean

**Requirements:**
- Only the original quest-giver can close their quest

## Read-Only Functions

### get-quest
Retrieves complete quest details.

**Parameters:** `quest-id` (uint)

**Returns:** Quest object or none

### get-adventurer-progress
Gets an adventurer's progress on a specific quest.

**Parameters:** 
- `adventurer` (principal)
- `quest-id` (uint)

**Returns:** Progress object or none

### get-adventurer-profile
Retrieves an adventurer's complete profile.

**Parameters:** `adventurer` (principal)

**Returns:** Profile object or none

### get-glory-ranking
Gets an adventurer's glory ranking details.

**Parameters:** `adventurer` (principal)

**Returns:** Glory ranking object or none

### get-quest-counter
Returns the total number of quests created.

**Returns:** uint

### get-total-bounties-paid
Returns the cumulative STX distributed as bounties.

**Returns:** uint

### get-realm-info
Gets quest count for a specific realm.

**Parameters:** `realm` (string-ascii 50)

**Returns:** Realm info object or none

### is-quest-finished
Checks if an adventurer has completed a quest.

**Parameters:**
- `adventurer` (principal)
- `quest-id` (uint)

**Returns:** boolean

### get-progress-percentage
Calculates completion percentage for a quest.

**Parameters:**
- `adventurer` (principal)
- `quest-id` (uint)

**Returns:** Percentage (0-100) or error

## Usage Examples

### Creating a Quest

```clarity
(contract-call? .questforge post-quest 
  "Slay the Dragon" 
  "A fearsome dragon terrorizes the village. Brave souls needed!"
  u5 
  u1000000 
  "Fire Mountains")
```

### Accepting a Quest

```clarity
(contract-call? .questforge accept-quest u1)
```

### Reporting Progress

```clarity
(contract-call? .questforge report-progress u1 u2)
```

### Collecting Bounty

```clarity
(contract-call? .questforge collect-bounty u1)
```

### Querying Quest Details

```clarity
(contract-call? .questforge get-quest u1)
```

## Error Codes

- `u100` - ERR_FORBIDDEN: Unauthorized action
- `u101` - ERR_QUEST_NOT_FOUND: Quest doesn't exist or unavailable
- `u102` - ERR_QUEST_ALREADY_ACCEPTED: Already accepted this quest
- `u103` - ERR_INVALID_STEP: Invalid step count
- `u104` - ERR_INSUFFICIENT_BOUNTY: Bounty amount too low
- `u105` - ERR_BOUNTY_TAKEN: Bounty already collected
- `u106` - ERR_QUEST_INCOMPLETE: Quest not finished
- `u107` - ERR_INVALID_OBJECTIVE: Invalid objective count

## Security Considerations

1. **Bounty Lock-in**: Quest bounties are locked in the contract upon quest creation
2. **Single Collection**: Bounties can only be collected once per adventurer
3. **Quest Ownership**: Only quest-givers can close their own quests
4. **Progress Validation**: Steps cannot exceed objectives (auto-caps at completion)
5. **Profile Initialization**: Automatic profile creation prevents missing data errors

## Deployment

Deploy this contract to the Stacks blockchain using Clarinet or the Stacks CLI:

```bash
clarinet deploy
```

## Testing

Use Clarinet to run comprehensive tests:

```bash
clarinet test
```

## Future Enhancements

- Multi-adventurer party quests
- Quest requirements and prerequisites
- Time-limited quests
- Quest difficulty ratings
- Reputation system
- Quest item/NFT rewards
- Guild system
- Quest chains and storylines