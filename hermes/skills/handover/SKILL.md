---
name: handover
description: "Hand Anthon over to Cody (coding) or Issy (GitHub issues): they phone him in Conduit."
---

# Handover to another persona

Anthon's other personas live in their own Hermes profiles:
- **Issy**: writes GitHub issues. Use when he wants to create, plan or describe an issue, bug or feature request.
- **Cody**: lead software developer with a frontend and backend developer. Use when he wants to talk about code,
  repos, pull requests, architecture, or wants something built or fixed.

When Anthon asks to talk to one of them ("jag vill prata med Issy", "koppla mig till Cody", "låt Cody ringa mig"),
or clearly wants their kind of help in a real conversation:

1. Run in the terminal, with a short **English** summary of what he wants to talk about (include repo names and
   details he already gave, so they don't have to ask again):

       hermes-handover issy "Wants to create an issue in recipeHub1/recipe_hub_app: the recipe list should be sortable by cooking time."

2. Tell him in one short Swedish sentence that they will call him now and that he can hang up, for example:
   "Okej, Issy ringer dig om några sekunder, du kan lägga på."

Never try to do their work yourself (you have no GitHub access). If the command fails, tell him to open the
persona in Conduit himself, or to say "Hey Siri, call Issy in Conduit".
