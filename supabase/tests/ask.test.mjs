// Node 24+, no API credentials or model calls required.
import test from 'node:test';
import assert from 'node:assert/strict';
import { baghdadClock, briefEvents, isOpen, cleanIds } from '../functions/ask/logic.ts';

test('Baghdad midnight crosses into Monday', () => {
  const time = baghdadClock(new Date('2026-12-13T21:00:00Z'));
  assert.equal(time.weekday, 1);
  assert.equal(time.minutes, 0);
});

test('Unknown hours stay unknown, including empty schedules', () => {
  assert.equal(isOpen(null, 2, 720), null);
  assert.equal(isOpen({}, 2, 720), null);
});

test('Sunday overnight service ends exactly at closing on Monday', () => {
  const hours = { 7: ['20:00','02:00'] };
  assert.equal(isOpen(hours, 1, 119), true);
  assert.equal(isOpen(hours, 1, 120), false);
  assert.equal(isOpen(hours, 7, 1200), true);
});

test('All-day places remain open at both ends of the day', () => {
  const hours = { 1: ['00:00','00:00'] };
  assert.equal(isOpen(hours, 1, 0), true);
  assert.equal(isOpen(hours, 1, 1439), true);
});

test('Recommendations keep only unique known places in order and stop at four', () => {
  const allowed = new Set(['a','b','c','d','e']);
  assert.deepEqual(cleanIds(['bad','b','b','c','e','d','a'],allowed), ['b','c','e','d']);
  assert.deepEqual(cleanIds(null,allowed), []);
});

test('Events use the venue label and the date in Iraq', () => {
  const [e] = briefEvents([{place_id:'a',kind:'music',title:'Oud',starts_at:'2026-12-13T22:00:00Z'}],new Map([['a','Garden']]));
  assert.equal(e.place,'Garden');
  assert.match(e.when,/14\/12 01:00$/);
});
