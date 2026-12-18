"""Review Beta 53 with the published portable Companion Beta 9."""

from reviewed_addon import ReviewedAddon

release = ReviewedAddon(
    beta=53,
    source="85896f15e8e628591520109a3747445aa7f456ac",
    addon="f8a0e69d2ea2d60555361a881b09c1b288f77cd7f95fee432ddc01defb37c485",
    complete="bbf674b3d532d1a8aa3eedace6301bbe01e6348bd489c24e1e828a2849d34403",
    companion="2.1.9-beta.9",
    executable="71abb17940c44bbee407bb6aa3b58f26e5b53b49272996d9ff936786bdf38329",
)

if __name__ == "__main__":
    release.main()
