# Tests for the dispatcher-invalidate syscall

plan(4);

my class Queue is repr('ConcBlockingQueue') { }
my $gc-event-type := nqp::newtype(nqp::knowhow(), 'VMArray');
nqp::composetype($gc-event-type, nqp::hash('array', nqp::hash('type', int)));

# Allocates objects that stay alive until the garbage collector runs a full
# collection. Returns 1 once one has run, or 0 if none ran.
sub run-full-collection() {
    my $queue := nqp::create(Queue);
    nqp::vmeventsubscribe($queue, nqp::hash('gcevent', $gc-event-type));
    my @kept;
    my int $full := 0;
    my int $rounds := 0;
    while !$full && $rounds < 1000 {
        my int $i := 0;
        while $i < 10000 {
            nqp::push(@kept, nqp::x('x', 100));
            $i++;
        }
        nqp::force_gc();
        my $event := nqp::queuepoll($queue);
        while !nqp::isnull($event) {
            $full := 1 if nqp::atpos_i($event, 4);
            $event := nqp::queuepoll($queue);
        }
        $rounds++;
    }
    nqp::vmeventsubscribe($queue, nqp::hash('gcevent', nqp::null()));
    $full
}

{
    my $chosen := 'before';
    nqp::register('invalidate-literal', -> $capture {
        nqp::delegate('boot-constant',
            nqp::syscall('dispatcher-insert-arg-literal-obj', $capture, 0, $chosen));
    });
    sub chosen() { nqp::dispatch('invalidate-literal') }

    chosen();
    $chosen := 'after';
    ok(chosen() eq 'before', 'a recorded dispatch program keeps the literal it recorded');
    nqp::syscall('dispatcher-invalidate');
    ok(chosen() eq 'after', 'a call site records again after dispatcher-invalidate');
}

{
    my $chosen := 'before';
    nqp::register('invalidate-literal-in-loop', -> $capture {
        nqp::delegate('boot-constant',
            nqp::syscall('dispatcher-insert-arg-literal-obj', $capture, 0, $chosen));
    });
    my @seen;
    my int $i := 0;
    while $i < 3 {
        nqp::push(@seen, nqp::dispatch('invalidate-literal-in-loop'));
        if $i == 0 {
            $chosen := 'after';
            nqp::syscall('dispatcher-invalidate');
        }
        $i++;
    }
    ok(nqp::join(',', @seen) eq 'before,after,after',
        'a call site in a running frame records again after dispatcher-invalidate');
}

{
    my int $full := 0;
    my $first-target := -> {
        nqp::syscall('dispatcher-invalidate');
        $full := run-full-collection();
        nqp::dispatch('boot-resume')
    };
    my $resumed-target := -> { 'resumed' };
    nqp::register('invalidate-then-resume',
        # Dispatch
        -> $capture {
            nqp::syscall('dispatcher-set-resume-init-args', $capture);
            nqp::delegate('boot-code-constant',
                nqp::syscall('dispatcher-insert-arg-literal-obj', $capture, 0, $first-target));
        },
        # Resume
        -> $capture {
            nqp::delegate('boot-code-constant',
                nqp::syscall('dispatcher-insert-arg-literal-obj', $capture, 0, $resumed-target));
        });
    my $result := nqp::dispatch('invalidate-then-resume');
    ok($full && $result eq 'resumed',
        'a dispatch resumes after dispatcher-invalidate and a full collection');
}
