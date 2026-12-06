// The earth bench's hash(x, y, s): ((x+4000)*73856093 ^ (y+4000)*19349663 ^ s*83492791) >>> 0, % 1000 / 1000.
// Integer maths wraps at 32 bits, as JavaScript's ^ does.
float earth_hash(float x, float y, float s) {
	uint h = (uint(int(x) + 4000) * 73856093u) ^ (uint(int(y) + 4000) * 19349663u) ^ (uint(int(s)) * 83492791u);
	return float(h % 1000u) / 1000.0;
}
