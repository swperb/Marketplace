# Marketplace

A World of Warcraft: Forever add-on that finds buyers for what is already in your bags.
Buyers do not need the add-on: it reads ordinary "WTB" chat messages and answers with ordinary whispers.

## Features

- **Poster board** of everyone buying in chat, with the items you are carrying first
- **Automatic mode** (asks before it is first turned on): whispers buyers, spots replies and puts the right items in the trade window
- **COD mail** filled in for you, with the price checked
- **Price check** against vendor prices and, if installed, Auctionator
- **Vendor saver** that warns you before you vendor something people want
- **Keep list** and **minimum offer**, so nothing you need is offered
- **Farm tab** ranking what to gather for your level and skills (rough estimates based on Classic)
- **Earnings tab** with ranks, best days, customers and items

You always press Trade and Send yourself.

## Install

Copy the `Marketplace` folder into `World of Warcraft\_forever_\Interface\AddOns` and restart the game.

## Commands

`/market` opens the board. Also: `/market auto`, `farm`, `earnings`, `settings`, `test`, `sound`, `clear`.

## Limits

- Understands English requests only.
- Does nothing in dungeons and raids, where the game restricts add-on chat.
- Early version: tested in a simulated client, with little testing in the real game so far.

## Tests

```
cd tests
npm install
npm test
```

## Support

Marketplace is free. If it helps you out, you can [leave a tip on Ko-fi](https://ko-fi.com/swperb).

## License

Open source under the [MIT License](LICENSE).
