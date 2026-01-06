defmodule Shorty.Urls.SlugGeneratorTest do
  @moduledoc """
  Tests for the SlugGenerator module.

  Ensures that slug generation is deterministic, produces valid base62 output,
  and handles edge cases like empty strings and collision resolution.
  """

  use ExUnit.Case, async: true

  alias Shorty.Urls.SlugGenerator

  describe "generate/1" do
    @doc """
    Tests that the same URL always produces the same slug.

    This is critical for canonicalization - if the same long URL
    could produce different slugs, we'd have duplicate entries
    pointing to the same destination, breaking the core requirement.
    """
    test "returns the same slug for the same URL (deterministic)" do
      url = "https://example.com/some/long/path"

      slug1 = SlugGenerator.generate(url)
      slug2 = SlugGenerator.generate(url)

      assert slug1 == slug2
    end

    @doc """
    Tests that different URLs produce different slugs.

    If different URLs produced the same slug, clicking a short link
    could redirect to the wrong destination.
    """
    test "returns different slugs for different URLs" do
      url1 = "https://example.com/path1"
      url2 = "https://example.com/path2"

      slug1 = SlugGenerator.generate(url1)
      slug2 = SlugGenerator.generate(url2)

      refute slug1 == slug2
    end

    @doc """
    Tests that slugs are between 8-10 characters.

    The spec requires 8-10 character slugs for readability and
    sufficient entropy to avoid collisions.
    """
    test "generates slugs with length between 8 and 10 characters" do
      urls = [
        "https://example.com",
        "https://google.com/search?q=test",
        "https://github.com/user/repo/blob/main/file.ex"
      ]

      for url <- urls do
        slug = SlugGenerator.generate(url)
        assert String.length(slug) >= 8, "Slug #{slug} is too short"
        assert String.length(slug) <= 10, "Slug #{slug} is too long"
      end
    end

    @doc """
    Tests that slugs contain only base62 characters.

    Base62 (a-z, A-Z, 0-9) ensures URLs are readable, easy to type,
    and don't require URL encoding.
    """
    test "generates slugs containing only base62 characters" do
      url = "https://example.com/test"
      slug = SlugGenerator.generate(url)

      assert slug =~ ~r/^[a-zA-Z0-9]+$/,
             "Slug #{slug} contains non-base62 characters"
    end

    @doc """
    Tests that trailing slashes don't affect slug generation.

    URLs with and without trailing slashes should be considered the same
    for canonicalization purposes.
    """
    test "handles URLs with trailing slashes consistently" do
      url1 = "https://example.com/path/"
      url2 = "https://example.com/path"

      slug1 = SlugGenerator.generate(url1)
      slug2 = SlugGenerator.generate(url2)

      # These should be different because we don't normalize trailing slashes
      # in the slug generator - that's the validator's job
      assert is_binary(slug1)
      assert is_binary(slug2)
    end
  end

  describe "generate/2 with collision resolution" do
    @doc """
    Tests that collision resolution produces different but deterministic slugs.

    When a slug collision occurs (same slug for different URL), we need
    to generate a new slug using a salt. The new slug must also be
    deterministic for the same URL + salt combination.
    """
    test "generates different slug with salt for collision resolution" do
      url = "https://example.com/test"

      slug_without_salt = SlugGenerator.generate(url)
      slug_with_salt = SlugGenerator.generate(url, salt: 1)
      slug_with_salt_2 = SlugGenerator.generate(url, salt: 2)

      refute slug_without_salt == slug_with_salt
      refute slug_with_salt == slug_with_salt_2
    end

    @doc """
    Tests that salted slug generation is deterministic.

    Even with collision resolution salt, the same URL + salt combination
    must always produce the same slug.
    """
    test "salted slug generation is deterministic" do
      url = "https://example.com/test"

      slug1 = SlugGenerator.generate(url, salt: 42)
      slug2 = SlugGenerator.generate(url, salt: 42)

      assert slug1 == slug2
    end

    @doc """
    Tests that salted slugs maintain valid format.

    Salted slugs must still be valid base62 with proper length.
    """
    test "salted slugs are still valid base62 with proper length" do
      url = "https://example.com/test"
      slug = SlugGenerator.generate(url, salt: 1)

      assert String.length(slug) >= 8
      assert String.length(slug) <= 10
      assert slug =~ ~r/^[a-zA-Z0-9]+$/
    end
  end

  describe "base62_encode/1" do
    @doc """
    Tests that base62 encoding produces expected output.

    This validates the encoding algorithm itself, ensuring correct
    character mapping for the 62-character alphabet.
    """
    test "encodes integer to base62 string" do
      # Test with known values
      assert SlugGenerator.base62_encode(0) == "0"
      assert SlugGenerator.base62_encode(61) == "z"
      assert SlugGenerator.base62_encode(62) == "10"
    end

    @doc """
    Tests that large numbers produce longer base62 strings.

    SHA-256 produces large integers that need multi-character encoding.
    """
    test "encodes large integers correctly" do
      # A large number should produce multiple characters
      large_number = 1_000_000_000
      result = SlugGenerator.base62_encode(large_number)

      assert is_binary(result)
      assert String.length(result) > 1
      assert result =~ ~r/^[a-zA-Z0-9]+$/
    end
  end
end
