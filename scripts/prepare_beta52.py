"""Review Beta 52 RC4 with the published portable Companion Beta 9."""

from reviewed_addon import ReviewedAddon

release = ReviewedAddon(
    beta=52,
    source="b849cb14e98360ffa172c59db5ac4362b9fee4b5",
    addon="eff790df6c45c648f54cd85924e30a824ad21af25b08edd293049c39a559d913",
    complete="970c45755537d834e741597419cbc59865900b2f80f0dabe681d19b26af2c17b",
    companion="2.1.9-beta.9",
    executable="71abb17940c44bbee407bb6aa3b58f26e5b53b49272996d9ff936786bdf38329",
)

if __name__ == "__main__":
    release.main()
