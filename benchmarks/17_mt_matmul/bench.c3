module bench;
import std::io;
import std::thread;

const usz MAT_N = 1024;
const int THREADS = 16;

struct WorkerArgs
{
	usz r0;
	usz r1;
	double* a;
	double* b;
	double* c;
}

fn int worker(void* arg)
{
	WorkerArgs* w = (WorkerArgs*)arg;
	usz n = MAT_N;
	for (usz i = w.r0; i < w.r1; i++)
	{
		double* ci = w.c + i * n;
		for (usz j = 0; j < n; j++)
		{
			ci[j] = 0.0;
		}
		double* ai = w.a + i * n;
		for (usz k = 0; k < n; k++)
		{
			double aik = ai[k];
			double* bk = w.b + k * n;
			for (usz j = 0; j < n; j++)
			{
				ci[j] += aik * bk[j];
			}
		}
	}
	return 0;
}

fn int main()
{
	usz n = MAT_N;
	usz nn = n * n;
	double* a = mem::malloc((sz)(nn * double::size));
	double* b = mem::malloc((sz)(nn * double::size));
	double* c = mem::malloc((sz)(nn * double::size));
	if (!a || !b || !c) unreachable("oom");

	for (usz i = 0; i < n; i++)
	{
		for (usz j = 0; j < n; j++)
		{
			a[i * n + j] = ((double)((i * 131 + j * 17) % 1024) - 512.0) / 512.0;
			b[i * n + j] = ((double)((i * 37 + j * 97) % 1024) - 512.0) / 512.0;
		}
	}

	Thread[THREADS] th;
	WorkerArgs[THREADS] args;
	usz rows_per = n / THREADS;
	for (int t = 0; t < THREADS; t++)
	{
		usz r0 = (usz)t * rows_per;
		args[t] = { .r0 = r0, .r1 = r0 + rows_per, .a = a, .b = b, .c = c };
		th[t].create(&worker, &args[t])!!;
	}
	for (int t = 0; t < THREADS; t++)
	{
		th[t].join()!!;
	}

	double trace = 0.0;
	for (usz i = 0; i < n; i++)
	{
		trace += c[i * n + i];
	}
	double sample = 0.0;
	for (usz idx = 0; idx < nn; idx += 7)
	{
		sample += c[idx];
	}

	mem::free(a);
	mem::free(b);
	mem::free(c);

	long tr = (long)(trace * 1000000.0 + (trace < 0.0 ? -0.5 : 0.5));
	long sp = (long)(sample * 1000000.0 + (sample < 0.0 ? -0.5 : 0.5));
	io::printfn("RESULT=%d:%d", tr, sp);
	return 0;
}
