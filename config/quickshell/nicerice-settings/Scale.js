// Internally use a factor. People type 87.5%, 87,5 or 0.875 interchangeably.
function parse(text) {
    const clean = text.trim().toLowerCase().replace(",",".")
    const match = clean.match(/^(\d+(?:\.\d*)?|\.\d+)\s*(%|x|×)?$/)
    if (!match) return NaN
    const n = Number(match[1])
    const factor = match[2] === "%" || (!match[2] && n > 4) ? n / 100 : n
    return factor >= .25 && factor <= 4 ? Math.round(factor * 10000) / 10000 : NaN
}
function format(factor) {
    return String(Math.round(factor * 10000) / 100).replace(".", ",") + "%"
}
function presets(current) {
    const values = [.5, .67, .75, .8, .85, .9, 1, 1.1, 1.25, 1.5, 1.75, 2, 2.5, 3]
    const rounded = Math.round(current * 10000) / 10000
    if (!values.includes(rounded)) values.push(rounded)
    return values.sort((a,b) => a-b).map(n => ({id:n, name:format(n)}))
}
