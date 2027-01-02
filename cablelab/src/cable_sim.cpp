// The one real cable. A small position-based world: cables, the things tied to them, and the
// solid shapes they wrap round. What this works out is both what you see and what holds you.
//
// The trick that matters: each cable's links are solved all at once, end to end (a tridiagonal
// system), so a pull reaches the far end in the same step and the cable does not stretch.
#include <gdextension_interface.h>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/rect2.hpp>
#include <algorithm>
#include <cmath>
#include <vector>

using namespace godot;

namespace {

struct V {
	double x = 0, y = 0, z = 0;
	V() {}
	V(double a, double b, double c) : x(a), y(b), z(c) {}
	V(const Vector3 &v) : x(v.x), y(v.y), z(v.z) {}
	Vector3 g() const { return Vector3(x, y, z); }
	V operator+(const V &o) const { return V(x + o.x, y + o.y, z + o.z); }
	V operator-(const V &o) const { return V(x - o.x, y - o.y, z - o.z); }
	V operator*(double s) const { return V(x * s, y * s, z * s); }
	V &operator+=(const V &o) { x += o.x; y += o.y; z += o.z; return *this; }
	V &operator-=(const V &o) { x -= o.x; y -= o.y; z -= o.z; return *this; }
	double dot(const V &o) const { return x * o.x + y * o.y + z * o.z; }
	double len() const { return std::sqrt(x * x + y * y + z * z); }
};

struct Hit { int body, point; double speed, push; V at; };
struct Box { double x0, z0, x1, z1, top; bool on; };
struct Post { double x, z, r, top; bool on; };
struct Hole { double x0, z0, x1, z1; };

struct Body {
	V p, q;               // where it is, and where it was one substep ago
	V drive;              // the speed it is trying to go (flat)
	double w = 1.0;       // one over its weight
	double r = 0.35;      // how wide it is
	double y = 0.5;       // the height its middle rides at
	double push = 30.0;   // how hard it can change its own speed, m/s^2
	double pull = 0.0;    // the force the cables put on it last step, newtons
	V pull_dir;
	double most = 20000.0; // no cable pulls it harder than this, newtons
	double fast = 20.0;    // nor drags it along faster than this, m/s
	double low = 0.0;     // ...from this height
	double torso = 0.3;   // how wide that is, if it wears cable
	bool own = false;     // it wears cable: that only touches its torso, and the last bit by where it is tied passes
	double top = 0.0;     // if above 0, it is in the cable's way up to this height, and in other bodies' way
};

struct Point {
	V p, q;
	double w = 1.0;
	int body = -1;        // tied to this body, at `off`
	V off;
	bool pin = false;     // held at `at` by the game
	V at;
	V to;                 // `off` or `at` is on its way to this by the end of the step
	double extra = 0.0;   // kilograms hung on it, a tip for one
	bool floor_touch = false;
};

struct Chain {
	std::vector<Point> pt;
	double rest = 2.0;    // whole length
	double seg = 0.16;    // the length a link likes to be
	double first = 0.16;  // link 0, which a winch changes
	double end_tension[2] = { 0.0, 0.0 };
	std::vector<V> bent;  // push of each bend so far this substep
	V end_force[2];       // what each end is pulled with, added up over a frame
	bool winch = false;   // length changes by adding and dropping points at the start
	bool active = true;
	bool ghost = false;   // passes through everything but the floor
	bool through = false; // no longer a ghost, but still part way through a wall or post
	bool gentle = false;  // things tied to it are braced and do not feel it
	double thick = 1.0;   // how many times the usual drag slows it
	double slip = 0.0;    // above 0, the winch's brake gives at this pull (newtons), up to slip_to metres out
	double slip_to = 0.0;
	double fast = 0.0;    // its own top speed, m/s, though never less than the hand that moves it. 0 is the usual: not much more than that hand
	double stiff = -1.0;  // its own bending stiffness, N m^2. Below 0 is the room's
	int pair_from = 0, pair_to = 0;  // folded double: points i and n-1-i for these i stay side by side
	double pair_gap = 0.08, pair_hold = 0.0;
	double twist = 0.0;   // those two strands wound round each other, in turns from the fist to the fold
	std::vector<V> wind;  // with a twist: where each point sits, from the middle line between the strands
	std::vector<V> side;  // and which way counts as no twist, along that line
	std::vector<Hit> hits;
	V air;                // the drag slows it to this speed, not to a stop: a loop carried by someone hangs with them
	double held = 0.0;    // how fast the quickest held point moves, m/s
	double hand = 0.0;    // the same, for a cable with a top speed of its own
	double rest_of(int i) const { return winch ? (i == 0 ? first : seg) : rest / double(pt.size() - 1); }
};

} // namespace

class CableSim : public RefCounted {
	GDCLASS(CableSim, RefCounted)

	std::vector<Chain> chains;
	std::vector<Body> bodies;
	std::vector<Box> boxes;
	std::vector<Post> posts;
	std::vector<Hole> holes;
	// scratch for the solver
	std::vector<V> n_;
	std::vector<double> diag_, off_, lam_, up_;

	static constexpr double RADIUS = 0.04;

public:
	double gravity = 14.0;
	double drag = 0.9;         // per second
	double floor_grip = 6.0;   // how fast sliding on the floor dies, per second
	double post_grip = 0.06;   // share of sliding lost per substep against a solid
	double bend = 0.25;        // how much it resists folding
	double link_mass = 0.22;   // kilograms a point
	static constexpr double slip_way = 0.075; // metres a brake gives before it slips
	double loose_speed = 3.0;  // the fastest it coasts when nothing holding it moves, m/s
	double straight = 10.0;    // stiffness against bending, newton square metres; `bend` adds to it over longer spans
	double stretch = 1000000.0; // newtons to pull it to twice its length. Not at all, and a tight cable shakes
	double roll = 120.0;        // how fast a twisted pair rolls over, radians a second
	double squash = 1.6;       // above 1, a link that is pushed shortens instead of kinking
	int substeps = 16;
	int passes = 3;

	void set_feel(double g, double d, double fg, double pg, double b, double m) {
		gravity = g; drag = d; floor_grip = fg; post_grip = pg; bend = b; link_mass = m;
		for (Chain &c : chains)
			for (Point &p : c.pt)
				if (loose(p)) p.w = light(c, p);
	}
	void set_shape(double st, double sq) { straight = st; squash = std::max(1.0001, sq); }
	void set_quality(int sub, int pas) { substeps = std::max(1, sub); passes = std::max(1, pas); }

	void clear() { chains.clear(); bodies.clear(); boxes.clear(); posts.clear(); holes.clear(); }

	int add_box(const Rect2 &r, double top) {
		boxes.push_back({ r.position.x, r.position.y, r.position.x + r.size.x, r.position.y + r.size.y, top, true });
		return int(boxes.size()) - 1;
	}
	void set_box(int i, bool on) { if (i >= 0 && i < int(boxes.size())) boxes[i].on = on; }
	int add_post(const Vector2 &c, double r, double top) {
		posts.push_back({ c.x, c.y, r, top, true });
		return int(posts.size()) - 1;
	}
	void add_hole(const Rect2 &r) { holes.push_back({ r.position.x, r.position.y, r.position.x + r.size.x, r.position.y + r.size.y }); }

	// ---- bodies ----
	int add_body(const Vector3 &at, double mass, double radius, double push) {
		Body b;
		b.p = b.q = V(at);
		b.w = 1.0 / mass;
		b.r = radius;
		b.y = at.y;
		b.push = push;
		bodies.push_back(b);
		return int(bodies.size()) - 1;
	}
	Vector3 body_pos(int b) const { return bodies[b].p.g(); }
	Vector3 body_velocity(int b) const { return ((bodies[b].p - bodies[b].q) * (1.0 / h_)).g(); }
	void set_body(int b, const Vector3 &at) { bodies[b].p = bodies[b].q = V(at); sync_ties(); }
	void drive_body(int b, const Vector2 &v) { bodies[b].drive = V(v.x, 0, v.y); }
	void set_body_push(int b, double push) { bodies[b].push = push; }
	void set_body_limits(int b, double newtons, double speed) { bodies[b].most = newtons; bodies[b].fast = speed; }
	// The winch's brake: it gives smoothly at this pull instead of jerking the cable. 0 locks it.
	void set_slip(int i, double newtons, double to) {
		Chain &c = chains[i];
		if (c.slip > 0 && newtons <= 0) {
			// What the brake had given stays out.
			double l = (c.pt[1].p - c.pt[0].p).len();
			if (l > c.first) { c.rest += l - c.first; c.first = l; }
		}
		c.slip = newtons;
		c.slip_to = to;
	}
	void set_body_solid(int b, double top, double low) { bodies[b].top = top; bodies[b].low = low; }
	void set_body_torso(int b, double low, double top, double radius) { bodies[b].low = low; bodies[b].top = top; bodies[b].torso = radius; bodies[b].own = true; }
	void set_active(int c, bool on) { chains[c].active = on; }
	// Made solid again part way through a wall, a cable would be thrown out of it to both sides. It goes
	// on through walls and posts until it is clear of them.
	void set_ghost(int c, bool on) {
		if (chains[c].ghost && !on) chains[c].through = true;
		chains[c].ghost = on;
	}
	void set_thick(int c, double times) { chains[c].thick = times; }
	void set_air(int c, const Vector3 &v) { chains[c].air = V(v); }
	void set_fast(int c, double mps) { chains[c].fast = mps; }
	void set_stiff(int c, double newton_m2) { chains[c].stiff = newton_m2; }
	void set_pair(int c, int from, int to, double gap, double hold) {
		Chain &k = chains[c];
		k.pair_from = std::max(0, from);
		k.pair_to = std::min(to, int(k.pt.size()) / 2);
		k.pair_gap = gap;
		k.pair_hold = std::min(1.0, std::max(0.0, hold));
	}
	// Winds a folded cable's two strands round each other: this many turns from the held end to the
	// fold. Needs set_pair. Bending then works on the pair as one rope, not on each strand's own coil.
	void set_stretch(double n) { stretch = std::max(1000.0, n); }
	void set_twist(int c, double turns) { chains[c].twist = turns; }
	// How long a folded cable must be for points i and n-1-i to be just this far from its ends, pulled
	// straight, with the twist it has. A tip's clamp holds a few points close together, so for a shot
	// give the first point in the clamp.
	double pair_length(int c, int i, double reach) const {
		const Chain &k = chains[c];
		int n = int(k.pt.size());
		double on = reach / std::max(1, index(k, i)), across = k.pair_gap * std::sin(3.141592653589793 * k.twist / (n / 2));
		return std::sqrt(on * on + across * across) * (n - 1);
	}
	// Which way point n-1-i lies from point i, so a tip at the fold can turn with the twist.
	Vector3 pair_dir(int c, int i) {
		Chain &k = chains[c];
		i = index(k, i);
		int n = int(k.pt.size());
		if (k.twist != 0 && k.pair_hold > 0) {
			wind_up(k, 0.0);
			return (k.wind[n - 1 - i] * (2.0 / k.pair_gap)).g();
		}
		V d = k.pt[n - 1 - i].p - k.pt[i].p;
		double l = d.len();
		return l > 1e-6 ? (d * (1.0 / l)).g() : Vector3(1, 0, 0);
	}
	void set_point_weight(int c, int i, double kg) {
		Point &p = chains[c].pt[index(chains[c], i)];
		p.extra = std::max(0.0, kg);
		if (loose(p)) p.w = light(chains[c], p);
	}
	// What a cable ran into during the last step: {body, point, speed (closing, m/s), push (N s), at}.
	Array hits(int c) const {
		Array out;
		for (const Hit &k : chains[c].hits) {
			Dictionary d;
			d["body"] = k.body; d["point"] = k.point; d["speed"] = k.speed; d["push"] = k.push; d["at"] = k.at.g();
			out.push_back(d);
		}
		return out;
	}
	void set_gentle(int c, bool on) { chains[c].gentle = on; }
	void kick_body(int b, const Vector3 &v) { bodies[b].q -= V(v) * h_; }
	double body_pull(int b) const { return bodies[b].pull; }
	Vector3 body_pull_dir(int b) const { return bodies[b].pull_dir.g(); }

	// ---- chains ----
	int add_chain(const PackedVector3Array &line, double length, double seg, bool winch) {
		Chain c;
		c.rest = length;
		c.seg = seg;
		c.winch = winch;
		c.pt.resize(line.size());
		for (int i = 0; i < line.size(); i++) {
			c.pt[i].p = c.pt[i].q = V(line[i]);
			c.pt[i].w = 1.0 / link_mass;
		}
		c.first = length - (line.size() - 2) * seg;
		chains.push_back(c);
		return int(chains.size()) - 1;
	}
	void reset_chain(int i, const PackedVector3Array &line) {
		Chain &c = chains[i];
		for (int k = 0; k < int(c.pt.size()) && k < line.size(); k++)
			c.pt[k].p = c.pt[k].q = V(line[k]);
		c.through = true;
	}
	int index(const Chain &c, int i) const { return i < 0 ? int(c.pt.size()) + i : i; }
	void tie(int chain, int i, int body, const Vector3 &off) {
		Chain &c = chains[chain];
		Point &p = c.pt[index(c, i)];
		if (p.body != body || p.pin) p.off = p.p - bodies[body].p;
		p.to = V(off);
		p.body = body;
		p.pin = false;
	}
	void pin(int chain, int i, const Vector3 &at) {
		Chain &c = chains[chain];
		Point &p = c.pt[index(c, i)];
		bool was = p.pin;
		p.body = -1;
		p.pin = true;
		if (!was) p.at = p.p;
		p.to = V(at);
		p.w = 0.0;
	}
	void free_point(int chain, int i) {
		Chain &c = chains[chain];
		Point &p = c.pt[index(c, i)];
		p.body = -1;
		p.pin = false;
		p.w = light(c, p);
	}
	// Give points a speed, or nudge them toward a place without killing their motion.
	void throw_point(int chain, int i, const Vector3 &vel) {
		Chain &c = chains[chain];
		Point &p = c.pt[index(c, i)];
		p.q = p.p - V(vel) * h_;
	}
	void lead_point(int chain, int i, const Vector3 &to, double how) {
		Chain &c = chains[chain];
		Point &p = c.pt[index(c, i)];
		V d = (V(to) - p.p) * how;
		p.p += d;
		p.q += d * 0.9;
	}
	void set_length(int chain, double length) {
		Chain &c = chains[chain];
		if (!c.winch) {
			c.rest = length;
			for (Point &p : c.pt)
				if (loose(p)) p.w = light(c, p);
			return;
		}
		resize(c, std::max(length, c.seg * 3.0));
	}
	double get_length(int chain) const { return chains[chain].rest; }
	double real_length(int chain) const {
		const Chain &c = chains[chain];
		double s = 0;
		for (size_t i = 0; i + 1 < c.pt.size(); i++) s += (c.pt[i + 1].p - c.pt[i].p).len();
		return s;
	}
	double tension_at(int chain, bool far_end) const { return chains[chain].end_tension[far_end ? 1 : 0]; }
	PackedVector3Array points(int chain) const {
		const Chain &c = chains[chain];
		PackedVector3Array out;
		out.resize(c.pt.size());
		Vector3 *w = out.ptrw();
		for (size_t i = 0; i < c.pt.size(); i++) w[i] = c.pt[i].p.g();
		return out;
	}
	// How far the cable is wound round a spot, in turns (signed).
	double turns_about(int chain, const Vector2 &at, double within) const {
		const Chain &c = chains[chain];
		double sum = 0;
		for (size_t i = 0; i + 1 < c.pt.size(); i++) {
			double ax = c.pt[i].p.x - at.x, az = c.pt[i].p.z - at.y;
			double bx = c.pt[i + 1].p.x - at.x, bz = c.pt[i + 1].p.z - at.y;
			if (ax * ax + az * az > within * within) continue;
			sum += std::atan2(ax * bz - az * bx, ax * bx + az * bz);
		}
		return sum / 6.283185307179586;
	}

	// ---- one frame ----
	double h_ = 1.0 / 960.0;

	// `substeps` is for a 60th of a second. Any screen speed gets steps of about the same size,
	// so the cable behaves the same at 30 frames a second and at 240.
	void step(double delta) {
		delta = std::min(std::max(delta, 0.001), 0.05);
		int many = std::max(2, int(std::lround(delta * 60.0 * substeps)));
		double h = delta / many;
		if (std::abs(h - h_) > 1e-9) {
			double k = h / h_;
			for (Body &b : bodies) b.q = b.p - (b.p - b.q) * k;
			for (Chain &c : chains)
				for (Point &p : c.pt) p.q = p.p - (p.p - p.q) * k;
			h_ = h;
		}
		for (Chain &c : chains) { c.end_force[0] = c.end_force[1] = V(); c.hits.clear(); }
		for (Body &b : bodies) { b.pull = 0; b.pull_dir = V(); }
		for (Chain &c : chains) {
			c.held = 0;
			for (Point &p : c.pt) {
				if (p.body >= 0) c.held = std::max(c.held, ((p.to - p.off) * (1.0 / (h * many)) + (bodies[p.body].p - bodies[p.body].q) * (1.0 / h)).len());
				else if (p.pin) c.held = std::max(c.held, (p.to - p.at).len() / (h * many));
			}
			if (c.through && !inside(c)) c.through = false;
			c.hand = std::min(c.held, 70.0);
			c.held = std::min(c.held, 20.0);
		}
		for (int s = 0; s < many; s++) {
			double t = 1.0 / (many - s);
			for (Chain &c : chains)
				for (Point &p : c.pt) {
					if (p.body >= 0) p.off += (p.to - p.off) * t;
					else if (p.pin) p.at += (p.to - p.at) * t;
				}
			substep(h);
		}
		double per = 1.0 / many;
		for (Chain &c : chains) { c.end_tension[0] = (c.end_force[0] * per).len(); c.end_tension[1] = (c.end_force[1] * per).len(); }
		for (Body &b : bodies) {
			double l = b.pull_dir.len();
			b.pull = l * per;
			if (l > 1e-9) b.pull_dir = b.pull_dir * (1.0 / l);
		}
	}

private:
	void give(Chain &c, double more) { resize(c, std::min(c.rest + more, std::max(c.rest, c.slip_to))); }
	void resize(Chain &c, double length) {
		c.first += length - c.rest;
		c.rest = length;
		while (c.first > c.seg * 1.5) {
			Point a = c.pt[0];
			Point n;
			double t = c.seg / c.first;
			n.p = a.p + (c.pt[1].p - a.p) * t;
			n.q = a.q + (c.pt[1].q - a.q) * t;
			n.w = 1.0 / link_mass;
			c.first -= c.seg;
			c.pt.insert(c.pt.begin() + 1, n);
		}
		while (c.first < c.seg * 0.5 && c.pt.size() > 3) {
			c.pt.erase(c.pt.begin() + 1);
			c.first += c.seg;
		}
		c.first = std::max(c.first, c.seg * 0.25);
	}
	bool in_hole(double x, double z) const {
		for (const Hole &o : holes)
			if (x > o.x0 && x < o.x1 && z > o.z0 && z < o.z1) return true;
		return false;
	}
	void sync_ties() {
		for (Chain &c : chains)
			for (Point &p : c.pt) {
				if (p.body >= 0) { p.p = bodies[p.body].p + p.off; p.w = bodies[p.body].w; }
				else if (p.pin) p.p = p.at;
			}
	}

	void substep(double h) {
		V fall(0, -gravity * h * h, 0);
		for (Body &b : bodies) {
			V v = b.p - b.q;
			double going = std::sqrt(v.x * v.x + v.z * v.z), top = std::max(b.fast, std::sqrt(b.drive.x * b.drive.x + b.drive.z * b.drive.z)) * h;
			if (going > top) v = v * (top / going);
			// It tries to reach the speed it is driving at, only so fast.
			double ex = b.drive.x * h - v.x, ez = b.drive.z * h - v.z;
			double e = std::sqrt(ex * ex + ez * ez), most = b.push * h * h;
			if (e > most) { ex *= most / e; ez *= most / e; }
			b.q = b.p;
			b.p.x += v.x + ex;
			b.p.z += v.z + ez;
			b.p.y = b.y;
		}
		for (Chain &c : chains) {
			if (!c.active) continue;
			// Cable never coasts much faster than what is moving it: it is heavy, it does not crack about.
			double limit = (c.fast > 0 ? std::max(c.fast, c.hand * 1.1) : c.held * 1.2 + loose_speed) * h;
			double keep = std::exp(-drag * c.thick * h);
			for (Point &p : c.pt) {
				if (p.body >= 0 || p.pin) { p.q = p.p; continue; }
				double k = p.extra > 0 ? std::exp(-drag * c.thick * h * weight_of(c) / (weight_of(c) + p.extra)) : keep; // a heavy tip flies on
				V v = (p.p - p.q - c.air * h) * k + c.air * h;
				double l = v.len();
				if (l > limit) v = v * (limit / l);
				p.q = p.p;
				p.p += v + fall;
			}
		}
		for (int it = 0; it < passes; it++) {
			sync_ties();
			for (Chain &c : chains) if (c.active) solve_links(c, h);
			for (Chain &c : chains) if (c.active) {
				if (c.pair_hold > 0 && c.twist != 0) wind_up(c, it == 0 ? h : 0.0);
				else { c.wind.clear(); c.side.clear(); }
				solve_bend(c, it == 0);
			}
			for (Chain &c : chains) if (c.active && c.pair_hold > 0) solve_pair(c);
			bodies_apart();
			for (Body &b : bodies) solve_body(b);
			for (Chain &c : chains) if (c.active) solve_solids(c, it == passes - 1);
		}
		sync_ties();
		// A last pass on the links, so what is drawn is the right length.
		for (Chain &c : chains) if (c.active) solve_links(c, h);
		for (Body &b : bodies) solve_body(b);
		sync_ties();
		for (Chain &c : chains) if (c.active) calm(c, 0.25);
		for (Chain &c : chains)
			if (c.active && c.winch && c.slip > 0) {
				double over = (c.pt[1].p - c.pt[0].p).len() - c.first - slip_way / (passes + 1);
				if (over > 0) give(c, std::min(over * 24.0, 12.0) * h);
			}
		// Floor friction.
		double slide = std::exp(-floor_grip * h);
		for (Chain &c : chains)
			if (c.active) for (Point &p : c.pt) {
				if (!p.floor_touch || p.body >= 0 || p.pin) continue;
				double mx = p.p.x - p.q.x, mz = p.p.z - p.q.z;
				double m = std::sqrt(mx * mx + mz * mz), still = 0.8 * gravity * h * h;
				double k = m <= still ? 0.0 : (m - still) / m * slide;
				p.p.x = p.q.x + mx * k;
				p.p.z = p.q.z + mz * k;
			}
	}

	// Rubber inside the cable: neighbours share their speed, which kills buzzing but not big waves.
	void calm(Chain &c, double k) {
		int n = int(c.pt.size());
		if (n < 3) return;
		V before = c.pt[0].p - c.pt[0].q;
		for (int i = 1; i + 1 < n; i++) {
			Point &p = c.pt[i];
			V v = p.p - p.q, next = c.pt[i + 1].p - c.pt[i + 1].q;
			if (loose(p)) p.q -= ((before + next) * 0.5 - v) * k;
			before = v;
		}
	}
	// All the links of one cable, solved together. Pulled, a link does not give. Pushed, it gives
	// somewhat, so spare cable bows out sideways the way a real one does.
	void solve_links(Chain &c, double h) {
		int m = int(c.pt.size()) - 1;
		if (m < 2) return;
		n_.resize(m); diag_.resize(m); off_.resize(m); lam_.resize(m); up_.resize(m);
		// Two strands wound into one rope give their length to the rope's middle line. Solved strand by
		// strand, whichever lies outside a bend would be too short, and a slack rope would curl up.
		bool wound = !c.wind.empty();
		auto off_mid = [&](int i) {
			return loose(c.pt[i]) ? c.wind[i] : (c.pt[i].p - c.pt[m - i].p) * 0.5;
		};
		for (int i = 0; i < m; i++) {
			V d = c.pt[i + 1].p - c.pt[i].p;
			double rest = c.rest_of(i);
			if (wound && i != m / 2) {
				d -= off_mid(i + 1) - off_mid(i);
				double over = (c.wind[i + 1] - c.wind[i]).len();
				rest = std::sqrt(std::max(rest * rest * 0.04, rest * rest - over * over));
			}
			double l = d.len(), err = l - rest, w = c.pt[i].w + c.pt[i + 1].w;
			n_[i] = l > 1e-9 ? d * (1.0 / l) : V(1, 0, 0);
			diag_[i] = w * (err > 0 ? 1.0001 : squash) + (err > 0 ? rest / (stretch * h * h) : 1e-9);
			lam_[i] = -err;
			// A slipping brake is a soft first link, which then pays out by how far it is pulled.
			if (i == 0 && c.slip > 0 && c.rest < c.slip_to && err > 0) diag_[i] += slip_way / (c.slip * h * h);
		}
		// Between two points held by the same thing there is nothing to solve.
		for (int i = 0; i < m; i++) {
			const Point &a = c.pt[i], &b = c.pt[i + 1];
			if ((a.body >= 0 && a.body == b.body) || (a.pin && b.pin)) { diag_[i] = 1.0; lam_[i] = 0.0; n_[i] = V(); }
		}
		for (int i = 0; i + 1 < m; i++) off_[i] = -c.pt[i + 1].w * n_[i].dot(n_[i + 1]);
		// Forward, then back.
		up_[0] = off_[0] / diag_[0];
		lam_[0] /= diag_[0];
		for (int k = 1; k < m; k++) {
			double den = std::max(1e-9, diag_[k] - off_[k - 1] * up_[k - 1]);
			up_[k] = k + 1 < m ? off_[k] / den : 0.0;
			lam_[k] = (lam_[k] - off_[k - 1] * lam_[k - 1]) / den;
		}
		for (int k = m - 2; k >= 0; k--) lam_[k] -= up_[k] * lam_[k + 1];
		for (int k = 0; k <= m; k++) {
			Point &p = c.pt[k];
			V d;
			if (k < m) d -= n_[k] * lam_[k];
			if (k > 0) d += n_[k - 1] * lam_[k - 1];
			if (p.body >= 0) {
				// It feels the links both ways, pulled and pushed. The push is what answers the bending next
				// to a clamp: left out, a slack cable pulled its ends together ten times too hard.
				if (c.gentle) continue;
				V pull;
				if (k < m) pull -= n_[k] * lam_[k];
				if (k > 0) pull += n_[k - 1] * lam_[k - 1];
				bodies[p.body].pull_dir += pull * (1.0 / (h * h));
				V by = pull * p.w;
				double most = bodies[p.body].most * p.w * h * h, l = by.len();
				if (l > most) by = by * (most / l);
				move(p, by);
				continue;
			}
			if (p.pin) continue;
			d = d * p.w;
			// A wild answer (the cable was folded flat) is taken in small bites.
			double l = d.len();
			if (l > 0.05) d = d * (0.05 / l);
			p.p += d;
		}
		double k2 = 1.0 / (h * h);
		c.end_force[0] -= n_[0] * (lam_[0] * k2);
		c.end_force[1] += n_[m - 1] * (lam_[m - 1] * k2);
	}
	void move(Point &p, const V &d) {
		if (p.w <= 0) return;
		if (p.body >= 0) {
			// It is the body that moves, and everything else tied to it with it.
			Body &b = bodies[p.body];
			V flat(d.x, 0, d.z);
			double l = flat.len();
			if (l > 0.08) flat = flat * (0.08 / l);
			b.p += flat;
			p.p = b.p + p.off;
		} else {
			p.p += d;
		}
	}

	// The cable resists bending like a real one: the sharper the bend, the harder it pushes back, in
	// newtons. So it has no zigzags at any fineness, and a wide loop hardly pulls on what it is round.
	// Neighbours next door are solved every pass, those further off once a substep.
	void solve_bend(Chain &c, bool first) {
		double own = c.stiff >= 0 ? c.stiff : straight;
		if (bend <= 0 && own <= 0) return;
		int n = int(c.pt.size());
		double l = std::max(0.005, c.rest_of(1));
		int near = std::max(1, int(std::lround(0.17 / l))); // metres to the neighbour looked at
		if (first) c.bent.assign(n, V());
		// Folded double and held so, the fold is clamped: it does not push to open up.
		int fold = n;
		if (c.pair_hold > 0 && c.pair_to > n / 2 - 2) fold = std::max(0, (n - 1 - int(c.pair_gap / (0.64 * l))) / 2);
		for (int s : { 1, near, near * 2 }) {
			if (s != 1 && (!first || near == 1)) continue;
			// On a short, finely cut loop the wide ones would only set it spinning like a skipping rope.
			double stiff = s == 1 ? own : (s == near ? 24.0 : 16.0) * bend * std::min(1.0, std::max(0.0, (l - 0.022) / 0.03));
			// Made stiff on purpose, like a club, it needs the long reach too, or it bends between the solves.
			if (s != 1 && c.stiff > straight) stiff = std::max(stiff, c.stiff);
			if (stiff <= 0) continue;
			double span = s * l, give = span * span * span * span / (stiff * l) / (h_ * h_);
			for (int i = s; i + s < n; i++) {
				if (i - s < n - 1 - fold && i + s > fold) continue;
				Point &a = c.pt[i - s], &m = c.pt[i], &b = c.pt[i + s];
				double sum = 4.0 * weight(m) + weight(a) + weight(b);
				if (sum <= 0) continue;
				V d = a.p + b.p - m.p * 2.0;
				if (!c.wind.empty()) d -= c.wind[i - s] + c.wind[i + s] - c.wind[i] * 2.0;
				V had = s == 1 ? c.bent[i] : V();
				V f = (d - had * give) * (1.0 / (sum + give));
				if (s == 1) c.bent[i] = had + f;
				bend_push(c, i, f * 2.0);
				bend_push(c, i - s, f * -1.0);
				bend_push(c, i + s, f * -1.0);
			}
		}
	}
	// Where each strand of a twisted pair belongs: round the middle line, a little further on at every
	// point. The side vector is carried along the line from the held end, so only the twist turns it.
	// It turns no faster than a rope rolls over, or one kink at his fist would spin all the rest.
	void wind_up(Chain &c, double dt) {
		int n = int(c.pt.size()), half = n / 2;
		c.wind.assign(n, V());
		bool fresh = int(c.side.size()) != half;
		if (fresh) c.side.assign(half, V());
		V side = c.pt[n - 1].p - c.pt[0].p, along;
		auto mid = [&](int i) { return (c.pt[i].p + c.pt[n - 1 - i].p) * 0.5; };
		auto cross = [](const V &a, const V &b) { return V(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x); };
		auto across = [&](const V &v) {
			V flat = v - along * v.dot(along);
			double l = flat.len();
			if (l < 1e-6) {
				V other = std::abs(along.y) < 0.9 ? V(0, 1, 0) : V(1, 0, 0);
				flat = other - along * other.dot(along);
				l = flat.len();
			}
			return flat * (1.0 / l);
		};
		double step = 6.283185307179586 * c.twist / half;
		for (int i = 0; i < half; i++) {
			V t = mid(std::min(i + 2, half - 1)) - mid(std::max(i - 2, 0));
			double l = t.len();
			if (l > 1e-6) along = t * (1.0 / l);
			V to = across(side);
			if (!fresh) {
				V was = across(c.side[i]);
				double off = std::atan2(cross(was, to).dot(along), was.dot(to)), most = roll * dt;
				if (std::abs(off) > most) {
					off = off > 0 ? most : -most;
					to = was * std::cos(off) + cross(along, was) * std::sin(off);
				}
			}
			side = c.side[i] = to;
			V out = (side * std::cos(step * i) + cross(along, side) * std::sin(step * i)) * (c.pair_gap * 0.5);
			c.wind[i] = out * -1.0;
			c.wind[n - 1 - i] = out;
		}
	}
	// Folded double, its two strands stay side by side and swing as one thick rope.
	void solve_pair(Chain &c) {
		int n = int(c.pt.size());
		double l = c.rest_of(1);
		for (int i = c.pair_from; i < c.pair_to; i++) {
			Point &a = c.pt[i], &b = c.pt[n - 1 - i];
			// The fold itself goes round freely: there is not enough cable between those to be that far apart.
			double gap = c.pair_gap;
			if (n - 1 - 2 * i < 2 || (n - 1 - 2 * i) * l * 0.64 < gap) continue;
			double wa = loose(a) ? a.w : 0.0, wb = loose(b) ? b.w : 0.0;
			if (wa + wb <= 0) continue;
			V d = b.p - a.p;
			double far = d.len();
			if (far < 1e-6) continue;
			// Twisted, it matters not only how far apart they are but which way.
			V off = c.wind.empty() ? d * ((far - gap) / far) : d - c.wind[i] * -2.0;
			V by = off * (c.pair_hold / (wa + wb));
			double most = 0.05 / std::max(wa, wb), size = by.len();
			if (size > most) by = by * (most / size);
			a.p += by * wa;
			b.p -= by * wb;
		}
	}
	double weight(const Point &p) const { return p.pin ? 0.0 : p.body >= 0 ? bodies[p.body].w : p.w; }
	// One share of a bend: it moves a loose point. On a held one it is a push on whatever holds it.
	void bend_push(Chain &c, int i, const V &f) {
		Point &p = c.pt[i];
		if (loose(p)) { p.p += f * p.w; return; }
		V force = f * (1.0 / (h_ * h_));
		if (i == 0) c.end_force[0] += force;
		if (i == int(c.pt.size()) - 1) c.end_force[1] += force;
		if (p.body < 0 || c.gentle) return;
		bodies[p.body].pull_dir += force;
		move(p, f * p.w);
	}
	static bool loose(const Point &p) { return p.body < 0 && !p.pin; }
	// Its weight goes by length, so a short loop is light and a long one heavy.
	double weight_of(const Chain &c) const { return link_mass / 0.17 * (c.winch ? c.seg : c.rest / double(c.pt.size() - 1)); }

	double light(const Chain &c, const Point &p) const { return 1.0 / (weight_of(c) + p.extra); }

	// The shortest way out of a box for a spot, with some clearance. Zero if it is outside.
	V box_out(const Box &b, const V &p, double r) const {
		double x0 = b.x0 - r, x1 = b.x1 + r, z0 = b.z0 - r, z1 = b.z1 + r, top = b.top + r;
		if (!(p.x > x0 && p.x < x1 && p.z > z0 && p.z < z1 && p.y < top)) return V();
		V out(x0 - p.x, 0, 0);
		double best = p.x - x0;
		if (x1 - p.x < best) { best = x1 - p.x; out = V(best, 0, 0); }
		if (p.z - z0 < best) { best = p.z - z0; out = V(0, 0, -best); }
		if (z1 - p.z < best) { best = z1 - p.z; out = V(0, 0, best); }
		if (top - p.y < best) { best = top - p.y; out = V(0, best, 0); }
		return out;
	}

	void bodies_apart() {
		for (size_t i = 0; i < bodies.size(); i++)
			for (size_t j = i + 1; j < bodies.size(); j++) {
				Body &a = bodies[i], &b = bodies[j];
				double dx = b.p.x - a.p.x, dz = b.p.z - a.p.z, d = std::sqrt(dx * dx + dz * dz), r = a.r + b.r;
				if (d >= r || d < 1e-6) continue;
				double k = (r - d) / (a.w + b.w) / d;
				a.p.x -= dx * k * a.w; a.p.z -= dz * k * a.w;
				b.p.x += dx * k * b.w; b.p.z += dz * k * b.w;
			}
	}
	void solve_body(Body &bd) {
		for (const Box &b : boxes) {
			if (!b.on || b.top < 0.2) continue;
			double cx = std::min(std::max(bd.p.x, b.x0), b.x1), cz = std::min(std::max(bd.p.z, b.z0), b.z1);
			double dx = bd.p.x - cx, dz = bd.p.z - cz, d = std::sqrt(dx * dx + dz * dz);
			if (d >= bd.r) continue;
			if (d > 1e-6) { bd.p.x += dx / d * (bd.r - d); bd.p.z += dz / d * (bd.r - d); }
			else { V o = box_out(b, V(bd.p.x, 0, bd.p.z), bd.r); bd.p.x += o.x; bd.p.z += o.z; }
		}
		for (const Post &o : posts) {
			if (!o.on) continue;
			double dx = bd.p.x - o.x, dz = bd.p.z - o.z, d = std::sqrt(dx * dx + dz * dz), r = o.r + bd.r;
			if (d < r && d > 1e-6) { bd.p.x = o.x + dx / d * r; bd.p.z = o.z + dz / d * r; }
		}
	}

	// Whether any of a cable that nobody holds is inside a wall or a post.
	bool inside(const Chain &c) const {
		for (const Point &p : c.pt) {
			if (p.pin || p.body >= 0) continue;
			for (const Box &b : boxes)
				if (b.on && p.p.y < b.top && p.p.x > b.x0 && p.p.x < b.x1 && p.p.z > b.z0 && p.p.z < b.z1) return true;
			for (const Post &o : posts) {
				double x = p.p.x - o.x, z = p.p.z - o.z;
				if (o.on && p.p.y < o.top && x * x + z * z < o.r * o.r) return true;
			}
		}
		return false;
	}

	// Which solids are near enough to a cable to matter this frame.
	std::vector<Box> near_boxes_;
	std::vector<Post> near_posts_;
	void find_near(const Chain &c) {
		near_boxes_.clear();
		near_posts_.clear();
		if (c.ghost || c.through) return;
		double x0 = 1e9, x1 = -1e9, z0 = 1e9, z1 = -1e9;
		for (const Point &p : c.pt) {
			x0 = std::min(x0, p.p.x); x1 = std::max(x1, p.p.x);
			z0 = std::min(z0, p.p.z); z1 = std::max(z1, p.p.z);
		}
		double m = RADIUS + 0.1;
		for (const Box &b : boxes) if (b.on && b.x0 < x1 + m && b.x1 > x0 - m && b.z0 < z1 + m && b.z1 > z0 - m) near_boxes_.push_back(b);
		for (const Post &o : posts) if (o.on && o.x - o.r < x1 + m && o.x + o.r > x0 - m && o.z - o.r < z1 + m && o.z + o.r > z0 - m) near_posts_.push_back(o);
	}

	void solve_solids(Chain &c, bool grip) {
		find_near(c);
		const std::vector<Box> &boxes = near_boxes_;
		const std::vector<Post> &posts = near_posts_;
		int n = int(c.pt.size());
		for (Point &p : c.pt) {
			p.floor_touch = false;
			if (p.body >= 0 || p.pin) continue;
			if (p.p.y < RADIUS && !in_hole(p.p.x, p.p.z)) {
				p.p.y = RADIUS;
				p.floor_touch = true;
			} else if (p.p.y < -3.0) p.p.y = -3.0;
			if (c.ghost || c.through) continue;
			for (const Box &b : boxes) {
				if (!b.on) continue;
				V o = box_out(b, p.p, RADIUS);
				if (o.x == 0 && o.y == 0 && o.z == 0) continue;
				p.p += o;
				if (grip) rub(p, o);
			}
			for (size_t k = 0; k < bodies.size(); k++) {
				Body &bd = bodies[k];
				if (bd.top <= 0 || p.p.y > bd.top || p.p.y < bd.low) continue;
				double dx = p.p.x - bd.p.x, dz = p.p.z - bd.p.z, d = std::sqrt(dx * dx + dz * dz), r = (bd.own ? bd.torso : bd.r) + RADIUS;
				if (d >= r || d < 1e-6) continue;
				if (bd.own) {
					int i = int(&p - &c.pt[0]), skip = int(0.55 / std::max(0.01, c.rest_of(1)));
					if ((c.pt[0].body == int(k) && i <= skip) || (c.pt[n - 1].body == int(k) && i >= n - 1 - skip)) continue;
					// Eased out, so stepping into it does not fling it.
					double k_ = (r - d) / d * 0.2;
					p.p.x += dx * k_; p.p.z += dz * k_;
					// It pushes back. Without this, a tight strand across his chest drives him along by itself.
					if (!c.gentle && p.w > 0) { bd.p.x -= dx * k_ * bd.w / p.w; bd.p.z -= dz * k_ * bd.w / p.w; }
					continue;
				}
				// The lighter gives way more.
				double wp = p.w, wb = bd.w, share_ = (r - d) / (wp + wb) / d;
				double in = ((bd.p.x - bd.q.x - p.p.x + p.q.x) * dx + (bd.p.z - bd.q.z - p.p.z + p.q.z) * dz) / d / h_;
				note(c, int(k), int(&p - &c.pt[0]), in, (r - d) / (wp + wb) / h_, p.p);
				p.p.x += dx * share_ * wp; p.p.z += dz * share_ * wp;
				bd.p.x -= dx * share_ * wb; bd.p.z -= dz * share_ * wb;
			}
			for (const Post &o : posts) {
				if (!o.on || p.p.y > o.top) continue;
				double dx = p.p.x - o.x, dz = p.p.z - o.z, d = std::sqrt(dx * dx + dz * dz), r = o.r + RADIUS;
				if (d >= r || d < 1e-6) continue;
				V push((dx / d) * (r - d), 0, (dz / d) * (r - d));
				p.p += push;
				if (grip) rub(p, push);
			}
		}
		if (c.ghost) return;
		// The middles of the links too, so the cable cannot slip through a corner or a thin post.
		for (int i = 0; i + 1 < n; i++) {
			Point &a = c.pt[i], &b = c.pt[i + 1];
			for (const Post &o : posts) {
				double reach = o.r + RADIUS;
				if (std::min(a.p.x, b.p.x) > o.x + reach || std::max(a.p.x, b.p.x) < o.x - reach || std::min(a.p.z, b.p.z) > o.z + reach || std::max(a.p.z, b.p.z) < o.z - reach) continue;
				double ex = b.p.x - a.p.x, ez = b.p.z - a.p.z, l2 = ex * ex + ez * ez;
				if (l2 < 1e-9) continue;
				double t = std::min(1.0, std::max(0.0, ((o.x - a.p.x) * ex + (o.z - a.p.z) * ez) / l2));
				if (t <= 0.0 || t >= 1.0) continue;
				double y = a.p.y + (b.p.y - a.p.y) * t;
				if (y > o.top) continue;
				double dx = a.p.x + ex * t - o.x, dz = a.p.z + ez * t - o.z, d = std::sqrt(dx * dx + dz * dz), r = o.r + RADIUS;
				if (d >= r || d < 1e-6) continue;
				share(a, b, t, V(dx / d * (r - d), 0, dz / d * (r - d)));
			}
			for (const Box &bx : boxes) {
				if (std::min(a.p.x, b.p.x) > bx.x1 + RADIUS || std::max(a.p.x, b.p.x) < bx.x0 - RADIUS || std::min(a.p.z, b.p.z) > bx.z1 + RADIUS || std::max(a.p.z, b.p.z) < bx.z0 - RADIUS) continue;
				// The stretch of the link that is inside the box's footprint.
				double t0 = 0.0, t1 = 1.0;
				if (!clip(a.p.x, b.p.x - a.p.x, bx.x0 - RADIUS, bx.x1 + RADIUS, t0, t1)) continue;
				if (!clip(a.p.z, b.p.z - a.p.z, bx.z0 - RADIUS, bx.z1 + RADIUS, t0, t1)) continue;
				double t = 0.5 * (t0 + t1);
				V at = a.p + (b.p - a.p) * t;
				V o = box_out(bx, at, RADIUS);
				if (o.x == 0 && o.y == 0 && o.z == 0) continue;
				share(a, b, t, o);
			}
		}
	}
	void note(Chain &c, int body, int point, double speed, double push, const V &at) {
		for (Hit &k : c.hits)
			if (k.body == body) {
				k.push += push;
				if (speed > k.speed) { k.speed = speed; k.point = point; k.at = at; }
				return;
			}
		c.hits.push_back({ body, point, speed, push, at });
	}
	static bool clip(double from, double way, double lo, double hi, double &t0, double &t1) {
		if (std::abs(way) < 1e-9) return from > lo && from < hi;
		double a = (lo - from) / way, b = (hi - from) / way;
		if (a > b) std::swap(a, b);
		t0 = std::max(t0, a);
		t1 = std::min(t1, b);
		return t0 < t1;
	}
	void share(Point &a, Point &b, double t, const V &o) {
		double u = 1.0 - t;
		double wa = (a.body >= 0 || a.pin) ? 0.0 : u, wb = (b.body >= 0 || b.pin) ? 0.0 : t;
		double s = u * wa + t * wb;
		if (s < 1e-6) return;
		s = std::max(s, 0.25); // one end held: no wild throw of the other
		a.p += o * (wa / s);
		b.p += o * (wb / s);
	}
	// Cable against a solid loses some of its sliding, so a wrap holds.
	void rub(Point &p, const V &normal) {
		V v = p.p - p.q;
		double l = normal.len();
		if (l < 1e-9) return;
		V n = normal * (1.0 / l);
		V along = v - n * v.dot(n);
		p.p -= along * post_grip;
	}

protected:
	static void _bind_methods() {
		ClassDB::bind_method(D_METHOD("set_feel", "gravity", "drag", "floor_grip", "post_grip", "bend", "link_mass"), &CableSim::set_feel);
		ClassDB::bind_method(D_METHOD("set_shape", "straight", "squash"), &CableSim::set_shape);
		ClassDB::bind_method(D_METHOD("set_quality", "substeps", "passes"), &CableSim::set_quality);
		ClassDB::bind_method(D_METHOD("clear"), &CableSim::clear);
		ClassDB::bind_method(D_METHOD("add_box", "rect", "top"), &CableSim::add_box);
		ClassDB::bind_method(D_METHOD("set_box", "i", "on"), &CableSim::set_box);
		ClassDB::bind_method(D_METHOD("add_post", "at", "radius", "top"), &CableSim::add_post);
		ClassDB::bind_method(D_METHOD("add_hole", "rect"), &CableSim::add_hole);
		ClassDB::bind_method(D_METHOD("add_body", "at", "mass", "radius", "push"), &CableSim::add_body);
		ClassDB::bind_method(D_METHOD("body_pos", "b"), &CableSim::body_pos);
		ClassDB::bind_method(D_METHOD("body_velocity", "b"), &CableSim::body_velocity);
		ClassDB::bind_method(D_METHOD("set_body", "b", "at"), &CableSim::set_body);
		ClassDB::bind_method(D_METHOD("drive_body", "b", "velocity"), &CableSim::drive_body);
		ClassDB::bind_method(D_METHOD("set_body_push", "b", "push"), &CableSim::set_body_push);
		ClassDB::bind_method(D_METHOD("kick_body", "b", "velocity"), &CableSim::kick_body);
		ClassDB::bind_method(D_METHOD("body_pull", "b"), &CableSim::body_pull);
		ClassDB::bind_method(D_METHOD("body_pull_dir", "b"), &CableSim::body_pull_dir);
		ClassDB::bind_method(D_METHOD("set_body_torso", "b", "low", "top", "radius"), &CableSim::set_body_torso);
		ClassDB::bind_method(D_METHOD("set_body_limits", "b", "newtons", "speed"), &CableSim::set_body_limits);
		ClassDB::bind_method(D_METHOD("set_slip", "chain", "newtons", "to"), &CableSim::set_slip);
		ClassDB::bind_method(D_METHOD("set_body_solid", "b", "top", "low"), &CableSim::set_body_solid, DEFVAL(0.0));
		ClassDB::bind_method(D_METHOD("set_ghost", "chain", "on"), &CableSim::set_ghost);
		ClassDB::bind_method(D_METHOD("set_thick", "chain", "times"), &CableSim::set_thick);
		ClassDB::bind_method(D_METHOD("set_gentle", "chain", "on"), &CableSim::set_gentle);
		ClassDB::bind_method(D_METHOD("set_active", "chain", "on"), &CableSim::set_active);
		ClassDB::bind_method(D_METHOD("set_fast", "chain", "mps"), &CableSim::set_fast);
		ClassDB::bind_method(D_METHOD("set_stiff", "chain", "newton_m2"), &CableSim::set_stiff);
		ClassDB::bind_method(D_METHOD("set_pair", "chain", "from", "to", "gap", "hold"), &CableSim::set_pair);
		ClassDB::bind_method(D_METHOD("set_stretch", "newtons"), &CableSim::set_stretch);
		ClassDB::bind_method(D_METHOD("set_twist", "chain", "turns"), &CableSim::set_twist);
		ClassDB::bind_method(D_METHOD("pair_length", "chain", "i", "reach"), &CableSim::pair_length);
		ClassDB::bind_method(D_METHOD("pair_dir", "chain", "i"), &CableSim::pair_dir);
		ClassDB::bind_method(D_METHOD("set_point_weight", "chain", "i", "kg"), &CableSim::set_point_weight);
		ClassDB::bind_method(D_METHOD("hits", "chain"), &CableSim::hits);
		ClassDB::bind_method(D_METHOD("set_air", "chain", "velocity"), &CableSim::set_air);
		ClassDB::bind_method(D_METHOD("add_chain", "line", "length", "seg", "winch"), &CableSim::add_chain);
		ClassDB::bind_method(D_METHOD("reset_chain", "chain", "line"), &CableSim::reset_chain);
		ClassDB::bind_method(D_METHOD("tie", "chain", "i", "body", "offset"), &CableSim::tie);
		ClassDB::bind_method(D_METHOD("pin", "chain", "i", "at"), &CableSim::pin);
		ClassDB::bind_method(D_METHOD("free_point", "chain", "i"), &CableSim::free_point);
		ClassDB::bind_method(D_METHOD("throw_point", "chain", "i", "velocity"), &CableSim::throw_point);
		ClassDB::bind_method(D_METHOD("lead_point", "chain", "i", "to", "how"), &CableSim::lead_point);
		ClassDB::bind_method(D_METHOD("set_length", "chain", "length"), &CableSim::set_length);
		ClassDB::bind_method(D_METHOD("get_length", "chain"), &CableSim::get_length);
		ClassDB::bind_method(D_METHOD("real_length", "chain"), &CableSim::real_length);
		ClassDB::bind_method(D_METHOD("tension_at", "chain", "far_end"), &CableSim::tension_at);
		ClassDB::bind_method(D_METHOD("points", "chain"), &CableSim::points);
		ClassDB::bind_method(D_METHOD("turns_about", "chain", "at", "within"), &CableSim::turns_about);
		ClassDB::bind_method(D_METHOD("step", "delta"), &CableSim::step);
	}
};

static void init_module(ModuleInitializationLevel level) {
	if (level == MODULE_INITIALIZATION_LEVEL_SCENE) GDREGISTER_CLASS(CableSim);
}
static void end_module(ModuleInitializationLevel level) {}

extern "C" GDExtensionBool GDE_EXPORT cable_sim_init(GDExtensionInterfaceGetProcAddress get, GDExtensionClassLibraryPtr lib, GDExtensionInitialization *init) {
	GDExtensionBinding::InitObject obj(get, lib, init);
	obj.register_initializer(init_module);
	obj.register_terminator(end_module);
	obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return obj.init();
}
