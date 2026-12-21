// The original two IDs remain readable by clients released before itineraries.
export function stopsOf(card) {
  const list = Array.isArray(card.stops) && card.stops.length
    ? card.stops : [card.place_id, card.second].map(place_id => ({place_id}));
  const seen = new Set();
  const stops = [];
  for (const item of list) {
    const id = item?.place_id;
    if (typeof id !== 'string' || !id || seen.has(id)) continue;
    seen.add(id);
    const stop = {place_id:id};
    if (typeof item.time === 'string' && /^([01]\d|2[0-3]):[0-5]\d$/.test(item.time)) stop.time = item.time;
    if (typeof item.note === 'string' && item.note.trim()) stop.note = item.note.trim().slice(0,100);
    stops.push(stop);
  }
  return stops;
}

export function setStops(card, list) {
  const stops = stopsOf({stops:list});
  if (!stops.length) throw Error('اختار محطة واحدة على الأقل');
  card.place_id = stops[0].place_id;
  if (stops[1]) card.second = stops[1].place_id;
  else delete card.second;
  if (stops.length > 1 || stops[0].note || stops[0].time) card.stops = stops;
  else delete card.stops;
}
