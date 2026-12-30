const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');

const source = fs.readFileSync('index.html', 'utf8');

test('daily collection total counts only explicitly quality-approved milk', () => {
  assert.match(source, /const collectedToday=state\.collections\.filter\(x=>x\.collection_date===today\(\) && x\.accepted===true && x\.quality_status==="Accepted"\)/);
});

test('reports and farmer ledger exclude pending, retest, quarantine and rejected milk', () => {
  assert.equal(source.split('x.accepted!==false').length - 1, 0);
  assert.equal(source.split('x.accepted===true&&x.quality_status==="Accepted"').length - 1, 6);
});

test('quality review derives accepted flag from the reviewed quality status', () => {
  assert.match(source, /accepted:f\.quality_status==="Accepted"/);
});
