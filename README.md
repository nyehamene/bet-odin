# Bet

A simple templating language for building UI components, written in [Odin](https://odin-lang.org/).

## Features

- Lightweight and fast templating engine
- Written in Odin for native performance
- Simple syntax for component-based UI generation

## Installation

### Prerequisites

- [Odin](https://odin-lang.org/) compiler (latest version)

### Build from Source

```bash
git clone https://github.com/nyehamene/bet-odin.git
cd bet
task build
```

This creates the `bet` executable in the project root.

## Usage

```bash
# Build a template file
./bet build -f template.bet

# Format a template file
./bet fmt -f template.bet

# Show help
./bet help

# Show version
./bet version
```

### Development

```bash
# Run with file watching (requires entr)
task watch -- build -f template.bet

# Run tests
task test

# Run tests with file watching
task test-watch
```

## Grammar Definition

The language grammar is defined in a separate repository: [better-template-grammar](https://github.com/nyehamene/better-template-grammar)

## Template Syntax

Bet uses a simple component-based syntax:

```
My_Fancy_Button :: component {
  text: "Click me";
  color: #fff;

  (button
    {style="color: \{color}"}
    (text))
}
```

## Project Structure

```
bet/
├── src/              # Source code
│   ├── bet/          # Core library (parser, tokenizer, AST)
│   ├── build.odin    # Build system
│   └── main.odin     # CLI entry point
├── Taskfile.yml      # Development tasks
```

## License

See [LICENSE](./LICENSE)
