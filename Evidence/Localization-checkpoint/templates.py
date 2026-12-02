from pathlib import Path
import re

base = Path(__file__).parent
clubs = ['Copa Libertadores', 'Copa do Brasil', 'FIFA Club World Cup']
cups = {locale: (lines[:4], dict(zip(clubs, lines[4:])))
        for locale, *lines in (line.split('|') for line in (base / 'templates.txt').read_text().splitlines())}

def cup_question(question, language):
    english = question['text']['en-US']
    explanation = question['explanation']['en-US']
    winner_question = re.fullmatch(r'Which club won the (.+?) in (\d{4})\?', english)
    final_question = re.fullmatch(r'Which club did (.+?) defeat in the (.+?) final for the (\d{4}) edition\?', english)
    outcome = re.fullmatch(
        r'(.+?) took the title against (.+?) in the (\d{4}) edition\.'
        r'(?: It was title number (\d+) for the club in this competition\.)?', explanation)
    if not outcome or not (winner_question or final_question):
        return None
    if winner_question:
        competition, year = winner_question.groups()
    else:
        _, competition, year = final_question.groups()
    winner, runner, outcome_year, titles = outcome.groups()
    assert year == outcome_year, question['id']
    forms, competition_names = cups[language]
    if competition not in competition_names:
        return None
    cup = competition_names[competition]
    values = dict(cup=cup, year=year, winner=winner, runner=runner, n=titles)
    prompt = forms[0 if winner_question else 1].format(**values)
    news = forms[2].format(**values)
    if titles:
        news += ('' if language == 'ja-JP' else ' ') + forms[3].format(**values)
    return prompt, news

stages = ['opening match', 'round of 16', 'quarter-finals', 'semi-finals', 'final']
world = {locale: (lines[:6], dict(zip(stages, lines[6:])))
         for locale, *lines in (line.split('|') for line in (base / 'world.txt').read_text().splitlines())}

def world_question(question, language, translations):
    english = question['text']['en-US']
    explanation = question['explanation']['en-US']
    forms, match_stages = world[language]
    local_team = lambda team: translations.get('o:' + team, team)

    opponent = re.fullmatch(r'Who did Brazil face in its (.+?) at the (\d{4}) men’s World Cup\?', english)
    score = re.fullmatch(r'What was the score in Brazil’s men’s World Cup match against (.+?) in (\d{4}), with Brazil first\?', english)
    squad = re.fullmatch(r'Which club did (.+?) represent when called up for Brazil’s (\d{4}) men’s World Cup squad\?', english)
    if opponent:
        stage, year = opponent.groups()
        result = re.fullmatch(r'Brazil played (.+?) and the score from Brazil’s perspective was ([0-9]+–[0-9]+)\.', explanation)
        if stage in match_stages and result:
            team, scoreline = result.groups()
            values = dict(stage=match_stages[stage], year=year, team=local_team(team), score=scoreline)
            return forms[0].format(**values), forms[1].format(**values)
    if score:
        team, year = score.groups()
        result = re.fullmatch(r'The official match record lists Brazil–(.+?) as ([0-9]+–[0-9]+)\.', explanation)
        if result:
            assert team == result[1], question['id']
            values = dict(team=local_team(team), year=year, score=result[2])
            return forms[2].format(**values), forms[3].format(**values)
    if squad:
        player, year = squad.groups()
        result = re.fullmatch(r'Brazil’s (\d{4}) squad list records (.+?) as a player from (.+?)\.', explanation)
        if result:
            assert (year, player) == result.groups()[:2], question['id']
            values = dict(player=player, year=year, club=result[3])
            return forms[4].format(**values), forms[5].format(**values)
    return None

awards = {locale: forms
          for locale, *forms in (line.split('|') for line in (base / 'awards.txt').read_text().splitlines())}

def award_prompt(english, language):
    named = re.fullmatch(r'Who won the (Golden|Silver|Bronze) Ball at the (\d{4}) FIFA Club World Cup\?', english)
    place = re.fullmatch(r'Where was the (\d{4}) Copa América played\?', english)
    champion = re.fullmatch(r'Which team won the (\d{4}) Copa América\?', english)
    forms = awards[language]
    if named:
        metal, year = named.groups()
        award = forms[{'Golden': 1, 'Silver': 2, 'Bronze': 3}[metal]]
        return forms[0].format(award=award, year=year)
    if place:
        return forms[4].format(year=place[1])
    if champion:
        return forms[5].format(year=champion[1])
    return None
