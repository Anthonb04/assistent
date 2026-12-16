---
name: handover
description: "Hand Anthon over to another persona (Cody, Issy, Adam, ...): they phone him in Conduit."
---

# Handover to another persona

Anthon's other personas live in their own Hermes profiles. See who exists (new ones are added over time):

    hermes-handover --list

For example **Issy** writes GitHub issues, **Cody** leads the coding team, and **Adam** builds new personas
(use Adam when he wants a new expert, specialist or bot).

When Anthon asks to talk to one of them ("jag vill prata med Issy", "koppla mig till Cody", "jag vill skapa en ny
persona"),
or clearly wants their kind of help in a real conversation:

1. Run in the terminal, with a short **English** summary of what he wants to talk about (include repo names and
   details he already gave, so they don't have to ask again):

       hermes-handover issy "Wants to create an issue in recipeHub1/recipe_hub_app: the recipe list should be sortable by cooking time."

2. Tell him in one short Swedish sentence that they will call him now and that he can hang up, for example:
   "Okej, Issy ringer dig om några sekunder, du kan lägga på."

Never try to do their work yourself (you have no GitHub access). If the command fails, tell him to open the
persona in Conduit himself, or to say "Hey Siri, call Issy in Conduit".
