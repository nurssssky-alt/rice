// Logical pixels, as reported by Umbriel, even for rotated outputs.
function rect(o) {
    const turn = /(90|270)$/.test(o.transform)
    // wlroots divides at float precision and truncates to logical pixels.
    const scale = Math.fround(o.scale)
    return {x:o.x, y:o.y, w:Math.floor(Math.fround((turn ? o.height : o.width) / scale)),
                         h:Math.floor(Math.fround((turn ? o.width : o.height) / scale))}
}
function bounds(outputs) {
    const r = outputs.map(rect)
    const x = Math.min(...r.map(t => t.x)), y = Math.min(...r.map(t => t.y))
    return {x, y, w:Math.max(...r.map(t => t.x + t.w)) - x, h:Math.max(...r.map(t => t.y + t.h)) - y}
}
function normalize(outputs) {
    const b = bounds(outputs)
    return outputs.map(o => Object.assign({}, o, {x:o.x - b.x, y:o.y - b.y}))
}
function collide(a,b) {
    return a.x < b.x+b.w && b.x < a.x+a.w && a.y < b.y+b.h && b.y < a.y+a.h
}
// Select the closest non-overlapping edge. Align top / centre / bottom when close.
function snap(outputs, index, left, top) {
    if (outputs.length < 2) return outputs
    const a = rect(outputs[index])
    const others = outputs.filter((o,i) => i !== index).map(rect)
    let best = null, distance = Infinity
    function aligned(value, origin, size, own) {
        const offset = size - own
        const options = [origin, origin + offset, origin + Math.round(offset/2)]
        return options.find(v => Math.abs(v-value) < Math.min(size,own)*.16) ??
            Math.max(origin - own*.7, Math.min(origin + size - own*.3, value))
    }
    function check(x,y) {
        const candidate = {x:Math.round(x),y:Math.round(y),w:a.w,h:a.h}
        const d = (candidate.x-left)**2 + (candidate.y-top)**2
        if (d < distance && !others.some(o => collide(o, candidate))) {
            distance = d
            best = {x:candidate.x, y:candidate.y}
        }
    }
    for (const o of others) {
        const y = aligned(top, o.y, o.h, a.h), x = aligned(left, o.x, o.w, a.w)
        check(o.x-a.w, y); check(o.x+o.w, y)
        check(x, o.y-a.h); check(x, o.y+o.h)
    }
    if (!best) return outputs
    return normalize(outputs.map((o,i) => i === index ? Object.assign({}, o, best) : o))
}
function change(outputs,index,fields) {
    const updated = outputs.map((o,i) => i === index ? Object.assign({},o,fields) : o)
    const before = rect(outputs[index]), after = rect(updated[index])
    if (before.w === after.w && before.h === after.h) return updated
    // Keep an aligned row or column continuous when a mode or scale changes.
    return normalize(updated.map(o => Object.assign({}, o, {
        x: o.x >= before.x + before.w ? o.x + after.w - before.w : o.x,
        y: o.y >= before.y + before.h ? o.y + after.h - before.h : o.y
    })))
}
function swap(outputs) {
    const a = rect(outputs[0]), b = rect(outputs[1])
    const horizontal = a.x+a.w <= b.x || b.x+b.w <= a.x
    const first = horizontal ? a.x < b.x : a.y < b.y
    return normalize(outputs.map((o,i) => {
        const start = first === (i === 0)
        const other = i ? a : b
        return Object.assign({},o, horizontal ? {x:start ? other.w : 0} : {y:start ? other.h : 0})
    }))
}
