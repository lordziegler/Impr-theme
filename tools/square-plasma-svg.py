#!/usr/bin/env python3
"""Square the rounded corners of a Plasma FrameSvg file (geometry only).

Usage: square-plasma-svg.py IN.svg OUT.svg
Exit 0: every non-shadow corner squared (or already square).
Exit 1: some corner could not be handled (listed on stderr).

Corner anatomy varies across Breeze source files:
  - Visible corners are usually a <g id="[prefix-]CORNER"> group containing
    one or more <path> children (a fill + a 1px border "ring"), drawn in a
    LOCAL coordinate system that is NOT necessarily anchored at (0,0) -- the
    group (or the path itself) carries its own translate/matrix transform.
  - Some corners are a single combined fill+ring <path id="[prefix-]CORNER">
    at the top level (no wrapping <g>), using evenodd fill-rule.
  - Mask layers (id prefix "mask-") trace most of the corner cell with
    straight edges and only use a curve for a small, deliberately-inset
    "anti-aliasing" arc that does NOT reach the true corner point -- for
    these, the true square bounds must come from the sibling
    mask-…-top/left/right/bottom edges (rect or straight path), not from the
    arc's own endpoints.
  - `shadow-*` corners are skipped entirely (blurred gradients).

For everything except masks, a curved corner is squared by replacing each
individual curve command (elliptical arc 'A'/'a', or a cubic Bezier 'C'/'c'
that approximates a circular arc, e.g. Inkscape's sodipodi:type="arc") with
two straight line segments through the exact right-angle corner point. That
point is one of exactly two candidates -- (x0,y1) or (x1,y0), where (x0,y0)
and (x1,y1) are the curve's start/end -- and is found by identifying which
candidate is the arc's *center* (elliptical: solved exactly from rx/ry/
sweep; cubic: approximated via the curve's own midpoint) and picking the
other one. This is transform-agnostic: it only touches local `d` coordinates,
so it works regardless of how the enclosing element is positioned.
"""
import re
import sys

CORner = r'(topleft|topright|bottomleft|bottomright)'
CURVE = re.compile(r'\bd="[^"]*[cCaAqQsS][^"]*"')
NUM = re.compile(r'-?\d+\.?\d*(?:[eE][-+]?\d+)?')
CMD_RE = re.compile(r'([MmLlHhVvCcSsQqTtZzAa])([^MmLlHhVvCcSsQqTtZzAa]*)')


def parse_numbers(s):
    return [float(x) for x in NUM.findall(s)]


def ellipse_arc_center(x0, y0, x1, y1, rx, ry, large, sweep):
    """Exact center of a (rot=0) elliptical arc from (x0,y0) to (x1,y1)."""
    rx, ry = abs(rx), abs(ry)
    if rx == 0 or ry == 0:
        return None
    dx2, dy2 = (x0 - x1) / 2.0, (y0 - y1) / 2.0
    den = rx * rx * dy2 * dy2 + ry * ry * dx2 * dx2
    if den == 0:
        return None
    num = rx * rx * ry * ry - rx * rx * dy2 * dy2 - ry * ry * dx2 * dx2
    ratio = max(0.0, num / den)
    sign = -1.0 if large == sweep else 1.0
    co = sign * (ratio ** 0.5)
    cxp = co * rx * dy2 / ry
    cyp = co * -ry * dx2 / rx
    return (cxp + (x0 + x1) / 2.0, cyp + (y0 + y1) / 2.0)


def square_one_curve(x0, y0, x1, y1, arc=None, bez=None):
    """Return the right-angle corner point that replaces this curve."""
    dx, dy = abs(x1 - x0), abs(y1 - y0)
    r = max(dx, dy)
    if r == 0 or r > 64:
        raise ValueError(f'implausible corner radius {r:g}')
    if abs(dx - dy) > max(0.5, 0.05 * r):
        raise ValueError(f'non-quarter-circle chord dx={dx:g} dy={dy:g}')
    cand_a = (x0, y1)
    cand_b = (x1, y0)
    if arc is not None:
        rx, ry, rot, large, sweep = arc
        if rot != 0:
            raise ValueError('rotated arc unsupported')
        c = ellipse_arc_center(x0, y0, x1, y1, rx, ry, large, sweep)
        if c is None:
            raise ValueError('degenerate arc (no center)')
        da = (c[0] - cand_a[0]) ** 2 + (c[1] - cand_a[1]) ** 2
        db = (c[0] - cand_b[0]) ** 2 + (c[1] - cand_b[1]) ** 2
        return cand_b if da < db else cand_a  # farther from center = true corner
    else:
        c1x, c1y, c2x, c2y = bez
        mx = 0.125 * x0 + 0.375 * c1x + 0.375 * c2x + 0.125 * x1
        my = 0.125 * y0 + 0.375 * c1y + 0.375 * c2y + 0.125 * y1
        da = (mx - cand_a[0]) ** 2 + (my - cand_a[1]) ** 2
        db = (mx - cand_b[0]) ** 2 + (my - cand_b[1]) ** 2
        return cand_a if da < db else cand_b  # closer to the bulge = true corner


def square_curve_commands(d):
    """Replace every C/A curve segment in `d` with straight lines through the
    right-angle corner, leaving all other commands untouched. Returns
    (new_d, count_replaced); raises ValueError if a command can't be handled."""
    out = []
    cx = cy = sx = sy = 0.0
    replaced = 0
    for m in CMD_RE.finditer(d):
        cmd, argstr = m.group(1), m.group(2)
        nums = parse_numbers(argstr)
        rel = cmd.islower()
        C = cmd.upper()
        if C == 'M':
            for i in range(0, len(nums), 2):
                x, y = nums[i], nums[i + 1]
                cx, cy = (cx + x, cy + y) if rel else (x, y)
            sx, sy = cx, cy
            out.append(m.group(0))
        elif C == 'L':
            for i in range(0, len(nums), 2):
                x, y = nums[i], nums[i + 1]
                cx, cy = (cx + x, cy + y) if rel else (x, y)
            out.append(m.group(0))
        elif C == 'H':
            for x in nums:
                cx = cx + x if rel else x
            out.append(m.group(0))
        elif C == 'V':
            for y in nums:
                cy = cy + y if rel else y
            out.append(m.group(0))
        elif C == 'Z':
            cx, cy = sx, sy
            out.append(m.group(0))
        elif C == 'C':
            if len(nums) % 6:
                raise ValueError('malformed C command')
            seg = []
            for i in range(0, len(nums), 6):
                x0, y0 = cx, cy
                c1x, c1y, c2x, c2y, ex, ey = nums[i:i + 6]
                if rel:
                    c1x, c1y = x0 + c1x, y0 + c1y
                    c2x, c2y = x0 + c2x, y0 + c2y
                    ex, ey = x0 + ex, y0 + ey
                if abs(ex - x0) < 1e-3 or abs(ey - y0) < 1e-3:
                    # No real 2D corner sweep (a straight edge encoded with a
                    # near-zero-deviation curve, e.g. floating-point fuzz) --
                    # just connect the endpoints directly.
                    seg.append(f' L {ex:g},{ey:g}')
                else:
                    corner = square_one_curve(x0, y0, ex, ey, bez=(c1x, c1y, c2x, c2y))
                    seg.append(f' L {corner[0]:g},{corner[1]:g} L {ex:g},{ey:g}')
                cx, cy = ex, ey
                replaced += 1
            out.append(''.join(seg))
        elif C == 'A':
            if len(nums) % 7:
                raise ValueError('malformed A command')
            seg = []
            for i in range(0, len(nums), 7):
                x0, y0 = cx, cy
                rx, ry, rot, large, sweep, ex, ey = nums[i:i + 7]
                if rel:
                    ex, ey = x0 + ex, y0 + ey
                if abs(ex - x0) < 1e-3 or abs(ey - y0) < 1e-3:
                    seg.append(f' L {ex:g},{ey:g}')
                else:
                    corner = square_one_curve(x0, y0, ex, ey, arc=(rx, ry, rot, large, sweep))
                    seg.append(f' L {corner[0]:g},{corner[1]:g} L {ex:g},{ey:g}')
                cx, cy = ex, ey
                replaced += 1
            out.append(''.join(seg))
        else:
            raise ValueError(f'unsupported path command {cmd!r}')
    return ''.join(out), replaced


def path_bbox(d):
    """Bounding box of a *straight-only* path (M/L/H/V/Z). Returns None if a
    curve command is present or the path can't be parsed."""
    if CURVE.search(f'd="{d}"'):
        return None
    xs, ys = [], []
    cx = cy = sx = sy = 0.0
    try:
        for m in CMD_RE.finditer(d):
            cmd, argstr = m.group(1), m.group(2)
            nums = parse_numbers(argstr)
            rel = cmd.islower()
            C = cmd.upper()
            if C == 'M':
                for i in range(0, len(nums), 2):
                    x, y = nums[i], nums[i + 1]
                    cx, cy = (cx + x, cy + y) if rel else (x, y)
                    xs.append(cx); ys.append(cy)
                sx, sy = cx, cy
            elif C == 'L':
                for i in range(0, len(nums), 2):
                    x, y = nums[i], nums[i + 1]
                    cx, cy = (cx + x, cy + y) if rel else (x, y)
                    xs.append(cx); ys.append(cy)
            elif C == 'H':
                for x in nums:
                    cx = cx + x if rel else x
                    xs.append(cx); ys.append(cy)
            elif C == 'V':
                for y in nums:
                    cy = cy + y if rel else y
                    xs.append(cx); ys.append(cy)
            elif C == 'Z':
                cx, cy = sx, sy
            else:
                return None
    except (ValueError, IndexError):
        return None
    if not xs:
        return None
    return min(xs), min(ys), max(xs) - min(xs), max(ys) - min(ys)


def path_points(d):
    """All vertices (M/L/H/V, in order) of a straight-only path, or None."""
    pts = []
    cx = cy = sx = sy = 0.0
    try:
        for m in CMD_RE.finditer(d):
            cmd, argstr = m.group(1), m.group(2)
            nums = parse_numbers(argstr)
            rel = cmd.islower()
            C = cmd.upper()
            if C == 'M':
                for i in range(0, len(nums), 2):
                    x, y = nums[i], nums[i + 1]
                    cx, cy = (cx + x, cy + y) if rel else (x, y)
                    pts.append((cx, cy))
                sx, sy = cx, cy
            elif C == 'L':
                for i in range(0, len(nums), 2):
                    x, y = nums[i], nums[i + 1]
                    cx, cy = (cx + x, cy + y) if rel else (x, y)
                    pts.append((cx, cy))
            elif C == 'H':
                for x in nums:
                    cx = cx + x if rel else x
                    pts.append((cx, cy))
            elif C == 'V':
                for y in nums:
                    cy = cy + y if rel else y
                    pts.append((cx, cy))
            elif C == 'Z':
                cx, cy = sx, sy
            else:
                return None
    except (ValueError, IndexError):
        return None
    return pts


def canonicalize_rect(d):
    """If `d` (straight commands only) traces exactly an axis-aligned
    rectangle, rewrite it as a clean 'M minx,miny H maxx V maxy H minx Z'.
    Otherwise return `d` unchanged (e.g. an L-shaped border ring)."""
    pts = path_points(d)
    if not pts:
        return d
    uniq = []
    for p in pts:
        if not uniq or abs(p[0] - uniq[-1][0]) > 1e-6 or abs(p[1] - uniq[-1][1]) > 1e-6:
            uniq.append(p)
    if uniq and abs(uniq[0][0] - uniq[-1][0]) < 1e-6 and abs(uniq[0][1] - uniq[-1][1]) < 1e-6:
        uniq = uniq[:-1]
    if len(uniq) != 4:
        return d
    xs = sorted(set(round(p[0], 6) for p in uniq))
    ys = sorted(set(round(p[1], 6) for p in uniq))
    if len(xs) != 2 or len(ys) != 2:
        return d
    minx, maxx = xs
    miny, maxy = ys
    if {(round(p[0], 6), round(p[1], 6)) for p in uniq} != {
        (minx, miny), (minx, maxy), (maxx, miny), (maxx, maxy)
    }:
        return d
    return f'M {minx:g},{miny:g} H {maxx:g} V {maxy:g} H {minx:g} Z'


def rect_attrs(src, eid):
    """(x, y, width, height) of a sibling edge, from a <rect> or a
    straight-only <path> sharing that id."""
    m = re.search(r'<rect[^>]*\bid="%s"[^>]*/?>' % re.escape(eid), src)
    if m:
        tag = m.group(0)
        get = lambda a: float(re.search(r'\b%s="([^"]+)"' % a, tag).group(1))
        x, y, w, h = get('x'), get('y'), get('width'), get('height')
        if 'scale(1,-1)' in tag:
            y = -(y + h)
        return x, y, w, h
    m = re.search(r'<path[^>]*\bid="%s"[^>]*/?>' % re.escape(eid), src)
    if m:
        dm = re.search(r'\bd="([^"]+)"', m.group(0))
        if dm:
            return path_bbox(dm.group(1))
    return None


def squared_local_path(m):
    """Replace a curved corner <path> tag (any local coordinate offset) with
    a version whose curves are squared."""
    tag = m.group(0)
    if not CURVE.search(tag):
        return tag
    d = re.search(r'\bd="([^"]+)"', tag).group(1)
    new_d, n = square_curve_commands(d)
    if n == 0:
        return tag
    new_d = canonicalize_rect(new_d)
    return re.sub(r'\bd="[^"]+"', f'd="{new_d}"', tag, count=1)


def main(inp, outp):
    src = open(inp).read()
    failures = []

    # Pass 1: <g id="[pfx-]CORNER"> wrappers with curved child paths.
    def fix_group(m):
        gid = m.group('gid')
        if 'shadow' in gid:
            return m.group(0)
        body = m.group('body')
        try:
            body2 = re.sub(r'<path\b[^>]*/?>', squared_local_path, body)
        except (ValueError, AttributeError) as e:
            failures.append(f'{gid}: {e}')
            return m.group(0)
        return m.group('open') + body2 + '</g>'

    src = re.sub(
        r'(?P<open><g\b[^>]*\bid="(?P<gid>(?:[\w-]+-)?%s)"[^>]*>)(?P<body>.*?)</g>' % CORner,
        fix_group, src, flags=re.S)

    # Pass 2: standalone <path id="[pfx-]CORNER">.
    # "mask-*" ids: derive true square bounds from sibling top/left/right/
    # bottom edges (the mask's own arc is deliberately inset for AA).
    # Everything else: square the path's own curve(s) directly.
    for m in list(re.finditer(r'<path\b[^>]*\bid="(?P<pid>(?:[\w-]+-)?%s)"[^>]*/?>' % CORner, src)):
        pid = m.group('pid')
        if 'shadow' in pid or not CURVE.search(m.group(0)):
            continue
        corner = re.search(CORner + '$', pid).group(1)
        pfx = pid[: -len(corner)]
        if pfx.startswith('mask'):
            hor = rect_attrs(src, pfx + ('left' if 'left' in corner else 'right'))
            ver = rect_attrs(src, pfx + ('top' if 'top' in corner else 'bottom'))
            if not hor or not ver:
                failures.append(f'{pid}: sibling edge rects not found')
                continue
            x, w = hor[0], hor[2]
            y, h = ver[1], ver[3]
            keep = ''.join(re.findall(r'\s(?:class|style|fill)="[^"]*"', m.group(0)))
            rect = f'<rect id="{pid}" x="{x:g}" y="{y:g}" width="{w:g}" height="{h:g}"{keep}/>'
            src = src.replace(m.group(0), rect)
        else:
            try:
                d = re.search(r'\bd="([^"]+)"', m.group(0)).group(1)
                new_d, n = square_curve_commands(d)
            except (ValueError, AttributeError) as e:
                failures.append(f'{pid}: {e}')
                continue
            if n:
                new_d = canonicalize_rect(new_d)
                new_tag = re.sub(r'\bd="[^"]+"', f'd="{new_d}"', m.group(0), count=1)
                src = src.replace(m.group(0), new_tag)

    # Final scan: any curved non-shadow corner left?
    for m in re.finditer(r'<(?:path|g)\b[^>]*\bid="((?:[\w-]+-)?%s)"[^>]*>' % CORner, src):
        eid = m.group(1)
        if 'shadow' in eid:
            continue
        blob = m.group(0)
        if m.group(0).startswith('<g'):
            gm = re.search(r'<g\b[^>]*\bid="%s"[^>]*>(.*?)</g>' % re.escape(eid), src, re.S)
            blob = gm.group(1) if gm else ''
        if CURVE.search(blob):
            failures.append(f'{eid}: still curved after processing')

    open(outp, 'w').write(src)
    if failures:
        print('\n'.join(f'UNHANDLED {inp}: {f}' for f in dict.fromkeys(failures)), file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1], sys.argv[2]))
