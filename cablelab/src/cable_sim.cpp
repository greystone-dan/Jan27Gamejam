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
	bool floor_touch = false;
};

struct Chain {
	std::vector<Point> pt;
	double rest = 2.0;    // whole length
	double seg = 0.16;    // the length a link likes to be
	double first = 0.16;  // link 0, which a winch changes
	double end_tension[2] = { 0.0, 0.0 };
	bool winch = false;   // length changes by adding and dropping points at the start
	bool active = true;
	bool ghost = false;   // passes through everything but the floor
	bool gentle = false;  // things tied to it are braced and do not feel it
	double slip = 0.0;    // above 0, the winch's brake gives at this pull (newtons), up to slip_to metres out
	double slip_to = 0.0;
	double held = 0.0;    // how fast the quickest held point moves, m/s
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
	static constexpr double slip_k = 600.0;
	double loose_speed = 3.0;  // the fastest it coasts when nothing holding it moves, m/s
	int substeps = 16;
	int passes = 3;

	void set_feel(double g, double d, double fg, double pg, double b, double m) {
		gravity = g; drag = d; floor_grip = fg; post_grip = pg; bend = b; link_mass = m;
		for (Chain &c : chains)
			for (Point &p : c.pt)
				if (loose(p)) p.w = 1.0 / weight_of(c);
	}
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
	void set_body_solid(int b, double top) { bodies[b].top = top; }
	void set_active(int c, bool on) { chains[c].active = on; }
	void set_ghost(int c, bool on) { chains[c].ghost = on; }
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
		p.w = 1.0 / weight_of(c);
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
				if (loose(p)) p.w = 1.0 / weight_of(c);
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

	void step(double delta) {
		double h = std::min(std::max(delta, 0.002), 0.034) / substeps;
		if (std::abs(h - h_) > 1e-9) {
			double k = h / h_;
			for (Body &b : bodies) b.q = b.p - (b.p - b.q) * k;
			for (Chain &c : chains)
				for (Point &p : c.pt) p.q = p.p - (p.p - p.q) * k;
			h_ = h;
		}
		for (Chain &c : chains) { c.end_tension[0] = c.end_tension[1] = 0; }
		for (Body &b : bodies) { b.pull = 0; b.pull_dir = V(); }
		for (Chain &c : chains) {
			c.held = 0;
			for (Point &p : c.pt) {
				if (p.body >= 0) c.held = std::max(c.held, ((p.to - p.off) * (1.0 / (h * substeps)) + (bodies[p.body].p - bodies[p.body].q) * (1.0 / h)).len());
				else if (p.pin) c.held = std::max(c.held, (p.to - p.at).len() / (h * substeps));
			}
			c.held = std::min(c.held, 20.0);
		}
		for (int s = 0; s < substeps; s++) {
			double t = 1.0 / (substeps - s);
			for (Chain &c : chains)
				for (Point &p : c.pt) {
					if (p.body >= 0) p.off += (p.to - p.off) * t;
					else if (p.pin) p.at += (p.to - p.at) * t;
				}
			substep(h);
		}
		double per = 1.0 / substeps;
		for (Chain &c : chains) { c.end_tension[0] *= per; c.end_tension[1] *= per; }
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
		double keep = std::exp(-drag * h);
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
			// Cable never coasts much faster than what is moving it: it is heavy, it does not crack about.
			double limit = (c.held * 1.2 + loose_speed) * h;
			for (Point &p : c.pt) {
				if (p.body >= 0 || p.pin) { p.q = p.p; continue; }
				V v = (p.p - p.q) * keep;
				double l = v.len();
				if (l > limit) v = v * (limit / l);
				p.q = p.p;
				p.p += v + fall;
			}
		}
		for (int it = 0; it < passes; it++) {
			sync_ties();
			for (Chain &c : chains) if (c.active) solve_links(c, h);
			if (it == 0) for (Chain &c : chains) if (c.active) solve_bend(c);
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
				double over = (c.pt[1].p - c.pt[0].p).len() - c.first - c.slip / (slip_k * (passes + 1));
				if (over > 0) give(c, std::min(over * 24.0, 12.0) * h);
			}
		// Floor friction.
		double slide = std::exp(-floor_grip * h);
		for (Chain &c : chains)
			for (Point &p : c.pt) {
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
		for (int i = 0; i < m; i++) {
			V d = c.pt[i + 1].p - c.pt[i].p;
			double l = d.len(), err = l - c.rest_of(i), w = c.pt[i].w + c.pt[i + 1].w;
			n_[i] = l > 1e-9 ? d * (1.0 / l) : V(1, 0, 0);
			diag_[i] = w * (err > 0 ? 1.0001 : 1.6) + 1e-9;
			lam_[i] = -err;
			// A slipping brake is a soft first link, which then pays out by how far it is pulled.
			if (i == 0 && c.slip > 0 && c.rest < c.slip_to && err > 0) diag_[i] += 1.0 / (slip_k * h * h);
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
				// What is tied to it is pulled by the cable, never shoved.
				if (c.gentle) continue;
				V pull;
				if (k < m && lam_[k] < 0) pull -= n_[k] * lam_[k];
				if (k > 0 && lam_[k - 1] < 0) pull += n_[k - 1] * lam_[k - 1];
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
		c.end_tension[0] += std::max(0.0, -lam_[0]) * k2;
		c.end_tension[1] += std::max(0.0, -lam_[m - 1]) * k2;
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

	// Thick cable does not like to curve: each point is drawn toward the middle of its neighbours,
	// near ones and ones further off, without adding any push to the cable as a whole.
	void solve_bend(Chain &c) {
		if (bend <= 0) return;
		int n = int(c.pt.size());
		double want = 0.17; // metres to the neighbour looked at, however fine the cable is cut
		int near = std::max(1, int(std::lround(want / std::max(0.005, c.rest_of(1)))));
		for (int s : { near, near * 2 }) {
			double k = (s == near ? 0.5 : 0.22) * bend;
			for (int i = s; i + s < n; i++) {
				Point &a = c.pt[i - s], &m = c.pt[i], &b = c.pt[i + s];
				V d = (a.p + b.p) * 0.5 - m.p;
				double wa = loose(a) ? 1.0 : 0.0, wm = loose(m) ? 1.0 : 0.0, wb = loose(b) ? 1.0 : 0.0;
				double sum = wm + 0.25 * (wa + wb);
				if (sum <= 0) continue;
				V f = d * (k / sum * 0.5);
				m.p += f * wm;
				a.p -= f * (0.5 * wa);
				b.p -= f * (0.5 * wb);
			}
		}
	}
	static bool loose(const Point &p) { return p.body < 0 && !p.pin; }
	// Its weight goes by length, so a short loop is light and a long one heavy.
	double weight_of(const Chain &c) const { return link_mass / 0.17 * (c.winch ? c.seg : c.rest / double(c.pt.size() - 1)); }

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

	void solve_solids(Chain &c, bool grip) {
		int n = int(c.pt.size());
		for (Point &p : c.pt) {
			p.floor_touch = false;
			if (p.body >= 0 || p.pin) continue;
			if (p.p.y < RADIUS && !in_hole(p.p.x, p.p.z)) {
				p.p.y = RADIUS;
				p.floor_touch = true;
			} else if (p.p.y < -3.0) p.p.y = -3.0;
			if (c.ghost) continue;
			for (const Box &b : boxes) {
				if (!b.on) continue;
				V o = box_out(b, p.p, RADIUS);
				if (o.x == 0 && o.y == 0 && o.z == 0) continue;
				p.p += o;
				if (grip) rub(p, o);
			}
			for (size_t k = 0; k < bodies.size(); k++) {
				Body &bd = bodies[k];
				if (bd.top <= 0 || p.p.y > bd.top) continue;
				double dx = p.p.x - bd.p.x, dz = p.p.z - bd.p.z, d = std::sqrt(dx * dx + dz * dz), r = bd.r + RADIUS;
				if (d >= r || d < 1e-6) continue;
				// The lighter gives way more.
				double wp = p.w, wb = bd.w, share_ = (r - d) / (wp + wb) / d;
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
				if (!o.on) continue;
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
				if (!bx.on) continue;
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
		ClassDB::bind_method(D_METHOD("set_body_limits", "b", "newtons", "speed"), &CableSim::set_body_limits);
		ClassDB::bind_method(D_METHOD("set_slip", "chain", "newtons", "to"), &CableSim::set_slip);
		ClassDB::bind_method(D_METHOD("set_body_solid", "b", "top"), &CableSim::set_body_solid);
		ClassDB::bind_method(D_METHOD("set_ghost", "chain", "on"), &CableSim::set_ghost);
		ClassDB::bind_method(D_METHOD("set_gentle", "chain", "on"), &CableSim::set_gentle);
		ClassDB::bind_method(D_METHOD("set_active", "chain", "on"), &CableSim::set_active);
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
