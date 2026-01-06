defmodule Shorty.Urls.SlugGenerator do
  @moduledoc """
  Generates deterministic short slugs from long URLs.

  Uses SHA-256 hashing with Base62 encoding to produce readable,
  URL-safe slugs that are always 8-10 characters. The same long URL
  will always produce the same slug, enabling canonicalization.

  Collision resolution is handled by appending a deterministic salt
  to the URL before hashing, ensuring reproducible results even when
  the primary slug is already taken by a different URL.
  """

  @base62_alphabet ~c"0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
  @slug_length 8

  @type salt_option :: {:salt, non_neg_integer()}

  @doc """
  Generates a deterministic slug from a long URL.

  The slug is derived from a SHA-256 hash of the URL, then encoded
  in Base62 and truncated to 8 characters. This provides ~47 bits
  of entropy (62^8 = ~218 trillion possibilities).

  ## Options

    * `:salt` - Integer salt for collision resolution. When a slug
      collision occurs with a different URL, incrementing the salt
      produces a new deterministic slug.

  ## Examples

      iex> SlugGenerator.generate("https://example.com")
      "3uH7Kp9W"

      iex> SlugGenerator.generate("https://example.com", salt: 1)
      "xY2mN4vQ"

  """
  @spec generate(String.t(), [salt_option()]) :: String.t()
  def generate(url, opts \\ []) do
    salt = Keyword.get(opts, :salt, 0)

    url
    |> apply_salt(salt)
    |> hash_url()
    |> base62_encode()
    |> truncate_to_slug()
  end

  @doc """
  Encodes a non-negative integer to a Base62 string.

  Base62 uses characters 0-9, A-Z, a-z (62 total), producing
  URL-safe strings without special characters that would require
  percent-encoding.

  ## Examples

      iex> SlugGenerator.base62_encode(0)
      "0"

      iex> SlugGenerator.base62_encode(61)
      "z"

      iex> SlugGenerator.base62_encode(62)
      "10"

  """
  @spec base62_encode(non_neg_integer()) :: String.t()
  def base62_encode(0), do: "0"

  def base62_encode(number) when is_integer(number) and number > 0 do
    encode_base62(number, [])
  end

  # Private Functions

  @spec apply_salt(String.t(), non_neg_integer()) :: String.t()
  defp apply_salt(url, 0), do: url
  defp apply_salt(url, salt), do: "#{url}::salt::#{salt}"

  @spec hash_url(String.t()) :: non_neg_integer()
  defp hash_url(url) do
    :sha256
    |> :crypto.hash(url)
    |> :binary.decode_unsigned(:big)
  end

  @spec encode_base62(non_neg_integer(), [char()]) :: String.t()
  defp encode_base62(0, acc), do: List.to_string(acc)

  defp encode_base62(number, acc) do
    remainder = rem(number, 62)
    char = Enum.at(@base62_alphabet, remainder)
    encode_base62(div(number, 62), [char | acc])
  end

  @spec truncate_to_slug(String.t()) :: String.t()
  defp truncate_to_slug(encoded) do
    String.slice(encoded, 0, @slug_length)
  end
end
