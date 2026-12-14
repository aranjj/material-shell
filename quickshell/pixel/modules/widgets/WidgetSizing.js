.pragma library

var cell = 88;
var cellHeight = 92;
var gap = 8;
var footprints = {
    Tile: [1, 1], Bar: [2, 1], Card: [2, 2], Banner: [4, 2], Large: [4, 4]
};

function span(n, unit) {
    return n * (unit === undefined ? cell : unit) + Math.max(0, n - 1) * gap;
}

function spanHeight(n) {
    return span(n, cellHeight);
}

function nameFor(size) {
    for (var name in footprints) {
        if (footprints[name][0] === size[0] && footprints[name][1] === size[1]) return name;
    }
    return "";
}

function fitsSurface(size, surface) {
    return size[0] <= 4 && size[1] <= 4;
}

function nearest(size, allowed, shrinkOnly) {
    if (!allowed || allowed.length === 0) return null;
    var width = Array.isArray(size) ? Number(size[0]) : 2;
    var height = Array.isArray(size) ? Number(size[1]) : 1;
    var best = null;
    var distance = Infinity;
    for (var i = 0; i < allowed.length; i++) {
        var candidate = allowed[i];
        if (shrinkOnly && (candidate[0] > width || candidate[1] > height)) continue;
        var score = Math.pow(candidate[0] - width, 2) + Math.pow(candidate[1] - height, 2);
        if (score < distance || (score === distance && best && candidate[0] * candidate[1] < best[0] * best[1])) {
            best = candidate;
            distance = score;
        }
    }
    return best ? best.slice() : null;
}
