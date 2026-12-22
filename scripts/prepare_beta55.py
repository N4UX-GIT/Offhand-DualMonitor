"""Review Beta 55 with the existing portable Companion Beta 9."""

from reviewed_addon import ReviewedAddon

release = ReviewedAddon(
    beta=55,
    source="97b261854be9dbfe9d9bd159f020823c8c6145c9",
    addon="892a7f7964271e189647800c1b24a1d94f26ab66edb682ddb5cf72c449ae2edf",
    complete="c0aff3d52713a5d40969a8e6bb658503172bff80af8f37dca503fb5403392e57",
    companion="2.1.9-beta.9",
    executable="71abb17940c44bbee407bb6aa3b58f26e5b53b49272996d9ff936786bdf38329",
    file_count=297,
)

if __name__ == "__main__":
    release.main()
