# Wamazon

A World of Warcraft: Forever add-on that finds buyers for what is already in your bags, and shows you what others are selling.
Nobody else needs the add-on: it reads ordinary "WTB" and "WTS" chat messages and answers with ordinary whispers.

## Features

- **Sell tab** with a WANTED poster for everyone buying in chat, with the items you are carrying first, then what was wanted in the last 7 days
- **Shop tab** listing everything being sold in chat: search it, sort by price or newest, and whisper a seller with one click
- **Reports**: hide a wrong listing with one click, and send it with a link that opens a filled-in bug report
- **Automatic mode** (asks before it is first turned on): whispers buyers, spots replies and puts the right items in the trade window. The first automatic whisper to each buyer mentions Wamazon; Settings turns that off
- **COD mail** filled in for you, with the price checked
- **Price check** against vendor prices and, if installed, Auctionator
- **Vendor saver** that warns you before you vendor something people want
- **Keep list** and **minimum offer**, so nothing you need is offered
- **Farm tab** ranking what to gather for your level and skills (rough estimates based on Classic)
- **Earnings tab** with ranks, best days, customers and items

You always press Trade and Send yourself.

## Install

Download `Wamazon-0.4.1.zip` from [Releases](https://github.com/swperb/Wamazon/releases/latest), unzip it into `World of Warcraft\_forever_\Interface\AddOns`, and restart the game.

## Commands

`/wamazon` opens the window. Also: `/wamazon sell`, `shop`, `missed`, `reports`, `auto`, `farm`, `earnings`, `settings`, `test`, `sound`, `clear`.

## Limits

- Understands English requests only.
- Does nothing in dungeons and raids, where the game restricts add-on chat.

## Tests

```
cd tests
npm install
npm test
```

## Support

Wamazon is free. If it helps you out, you can [leave a tip on Ko-fi](https://ko-fi.com/swperb).

## License

Open source under the [MIT License](LICENSE).
