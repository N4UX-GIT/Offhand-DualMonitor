"""Review Beta 52 RC2 with the published portable Companion Beta 8."""

from reviewed_addon import ReviewedAddon

release = ReviewedAddon(
    beta=52,
    source="2056ce80cb18061c2afe22f48476593b1f8084fe",
    addon="165ab850414d0503dc7dddf38701ad66ee664dd538e89b8db307e03958316244",
    complete="d9bbdee410f4cfde48236c0c20dd913f0862caa44bd4acdd61ce88fabd789fcf",
    companion="2.1.9-beta.8",
    executable="2df1c0f59d726d29cc5f0451c017eb609d29d935562ab5cc07ffa0a9b538b79b",
)

if __name__ == "__main__":
    release.main()
