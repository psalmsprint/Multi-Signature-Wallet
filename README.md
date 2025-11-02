

# Multi-Signature Wallet

This project is a simple and secure **multi-signature wallet** built with **Foundry**.
It allows multiple owners to manage and approve transactions together before they are executed.

---

## Features

* Add and remove wallet owners
* Submit and confirm transactions
* Execute transactions only after enough confirmations
* Reentrancy protection
* Custom errors for gas efficiency
* Full test coverage for core logic

---

## How it Works

1. The wallet starts with a set of owners and a required number of confirmations.
2. Any owner can create a new transaction.
3. Other owners can confirm or revoke that transaction.
4. Once the number of confirmations meets the required threshold, the transaction can be executed.
5. Reentrancy guard prevents any reentrant calls during execution.
---

## Commands

Run tests:

```bash
forge test -vvv
```

Check coverage:

```bash
forge coverage
```

---

## License

MIT © 2025 0xNicos

---
