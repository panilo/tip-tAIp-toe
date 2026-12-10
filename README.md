# tip-tAIp-toe

A small, responsive tic-tac-toe game for one person and a learning agent. You play as **X** and TAI plays as **O**. TAI uses Q-learning to improve from game outcomes and saves its learned Q-table in your browser.

The project was inspired by [NinjaDuel](https://github.com/DeveloperPuneet/NinjaDuel).

## Play

No build step or package install is required.

1. Clone the repository or download its files.
2. Open `index.html` in a modern browser.
3. The first player is chosen at random. If either player wins, they start the next round. After a draw, the other player starts.
4. After a round ends, select **See the board** to dismiss the result animation and review the final position.
5. Play more rounds. TAI keeps its learning between visits in the same browser.
6. Use the theme switch in the header to change between dark and light mode. Your choice is saved in this browser. Light mode gives X a red finish and O a blue finish.

The starter rotation applies to consecutive rounds in the same page session. Refreshing the page begins a new match with a random starter.
If you press **Play again** before a round ends, the same player keeps the opening move.

You can also serve the folder with any static web server, for example:

```sh
python3 -m http.server 8000
```

Then open <http://localhost:8000>.

## How the learning works

TAI stores a Q-value for each board position and available move. After your move, it updates the value for its previous move using the reward and the best estimated value of the next position:

```text
Q(s, a) = Q(s, a) + learning_rate × (reward + discount_factor × best_next_Q - Q(s, a))
```

An agent win gives a positive reward, a human win gives a negative reward, and a draw gives a small positive reward. TAI uses an exploration rate to occasionally try another legal move; immediate wins and blocks take priority. Its Q-table is saved to `localStorage`, so learning is specific to the browser and device you use. The session scoreboard resets when the page is refreshed; the learned game count and Q-table persist.

Use **Reset what TAI learned** to clear its stored Q-table and learning count. This does not reset the current session's scoreboard.

## Project files

- `index.html` — page structure and accessible game controls.
- `style.css` — responsive layout, colors, and visual design.
- `game.js` — tic-tac-toe rules, Q-learning, and browser persistence.
- `favicon.svg` — the X/O icon shown in browser tabs.
- `favicon-light.svg` — the red-and-blue X/O icon used in light mode.

This project uses plain HTML, CSS, and JavaScript. The fonts are loaded from Google Fonts; the game itself has no runtime dependencies.
