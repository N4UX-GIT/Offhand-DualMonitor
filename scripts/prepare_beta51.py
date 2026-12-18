"""Review the frozen Beta 51 archives."""

from prepare_beta50 import EXE, HASHES
from reviewed_addon import ReviewedAddon

release = ReviewedAddon(
    beta=51,
    source="87000e037c8b71de63900a1972cc1cb8c8feae06",
    addon="fec366f43f34b17ab660797dfe703f8a8a36690418e4e5d50f372d589f0b46c0",
    complete="fa35961aca4d77d40b22e68e0eb3cefac983d510f1837dfd573f70565f0dff89",
    companion="2.1.9-beta.7",
    executable=HASHES[EXE],
    # This live installation differed from the published portable build.
    live_exe="6a700241e2306347625ea7dd6ca8220439c7564b1cf862c91fb3ad97799564c7",
)

if __name__ == "__main__":
    release.main()
