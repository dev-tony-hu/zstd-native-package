using System.Buffers;
using System.IO.Compression;
using System.Text;
using ZstdDotnet;

namespace PackageCompatibility.Validation;

public class PackageCompatibilityValidationTests
{
	[Fact]
	public void ZstdDotnet_CompressedData_CanBeDecompressedByBackporting()
	{
		byte[] original = CreatePayload();
		byte[] compressed = CompressWithZstdDotnet(original);

		byte[] restored = DecompressWithBackporting(compressed);

		Assert.Equal(original, restored);
	}

	[Fact]
	public void Backporting_CompressedData_CanBeDecompressedByZstdDotnet()
	{
		byte[] original = CreatePayload();
		byte[] compressed = CompressWithBackporting(original);

		byte[] restored = DecompressWithZstdDotnet(compressed);

		Assert.Equal(original, restored);
	}

	[Fact]
	public void ZstdDotnet_ChunkedCompressedData_CanBeReadByBackporting()
	{
		byte[] original = Enumerable.Range(0, 100_000).Select(i => (byte)(i % 251)).ToArray();
		byte[] compressed = CompressWithZstdDotnetChunked(original);

		byte[] restored = DecompressWithBackportingChunked(compressed);

		Assert.Equal(original, restored);
	}

	[Fact]
	public void ZstdEncoder_CompressedData_BackportingReadAfterEnd_ReturnsZeroWithoutThrowing()
	{
		byte[] original = CreatePayload();
		byte[] compressed = CompressWithLowLevelZstdEncoder(original);

		using var input = new MemoryStream(compressed);
		using var stream = new ZstandardStream(input, CompressionMode.Decompress, leaveOpen: true);
		using var output = new MemoryStream();

		byte[] buffer = new byte[257];
		Exception? readException = Record.Exception(() =>
		{
			int read;
			while ((read = stream.Read(buffer, 0, buffer.Length)) > 0)
			{
				output.Write(buffer, 0, read);
			}
		});

		Assert.Null(readException);
		Assert.Equal(original, output.ToArray());

		Exception? eofException = Record.Exception(() =>
		{
			int readAfterEnd = stream.Read(buffer, 0, buffer.Length);
			Assert.Equal(0, readAfterEnd);
		});

		Assert.Null(eofException);
	}

	private static byte[] CreatePayload()
	{
		return Encoding.UTF8.GetBytes(string.Join('|', Enumerable.Repeat("package-compatibility-validation", 512)));
	}

	private static byte[] CompressWithZstdDotnet(byte[] payload)
	{
		using var output = new MemoryStream();
		using (var stream = new ZstdStream(output, CompressionMode.Compress, leaveOpen: true))
		{
			stream.Write(payload, 0, payload.Length);
		}

		return output.ToArray();
	}

	private static byte[] CompressWithZstdDotnetChunked(byte[] payload)
	{
		using var output = new MemoryStream();
		using (var stream = new ZstdStream(output, CompressionMode.Compress, leaveOpen: true))
		{
			int offset = 0;
			while (offset < payload.Length)
			{
				int chunkSize = Math.Min(137, payload.Length - offset);
				stream.Write(payload, offset, chunkSize);
				offset += chunkSize;
			}
		}

		return output.ToArray();
	}

	private static byte[] CompressWithBackporting(byte[] payload)
	{
		using var output = new MemoryStream();
		using (var stream = new ZstandardStream(output, CompressionMode.Compress, leaveOpen: true))
		{
			stream.Write(payload, 0, payload.Length);
		}

		return output.ToArray();
	}

	private static byte[] CompressWithLowLevelZstdEncoder(byte[] payload)
	{
		using var encoder = new ZstdEncoder(3);
		var output = new ArrayBufferWriter<byte>();
		byte[] destination = new byte[128];
		int consumedTotal = 0;

		while (true)
		{
			ReadOnlySpan<byte> source = payload.AsSpan(consumedTotal);
			bool isFinalBlock = consumedTotal == 0 || source.Length > 0;
			var status = encoder.Compress(source, destination, out int consumed, out int written, isFinalBlock: isFinalBlock);

			consumedTotal += consumed;
			if (written > 0)
			{
				output.Write(destination.AsSpan(0, written));
			}

			if (status == System.Buffers.OperationStatus.Done && consumedTotal == payload.Length)
			{
				break;
			}

			if (status == System.Buffers.OperationStatus.DestinationTooSmall)
			{
				continue;
			}

			if (status == System.Buffers.OperationStatus.NeedMoreData)
			{
				continue;
			}
		}

		return output.WrittenSpan.ToArray();
	}

	private static byte[] DecompressWithBackporting(byte[] compressed)
	{
		using var input = new MemoryStream(compressed);
		using var output = new MemoryStream();
		using var stream = new ZstandardStream(input, CompressionMode.Decompress, leaveOpen: true);

		stream.CopyTo(output);
		return output.ToArray();
	}

	private static byte[] DecompressWithBackportingChunked(byte[] compressed)
	{
		using var input = new MemoryStream(compressed);
		using var output = new MemoryStream();
		using var stream = new ZstandardStream(input, CompressionMode.Decompress, leaveOpen: true);

		byte[] buffer = new byte[211];
		int read;
		while ((read = stream.Read(buffer, 0, buffer.Length)) > 0)
		{
			output.Write(buffer, 0, read);
		}

		return output.ToArray();
	}

	private static byte[] DecompressWithZstdDotnet(byte[] compressed)
	{
		using var input = new MemoryStream(compressed);
		using var output = new MemoryStream();
		using var stream = new ZstdStream(input, CompressionMode.Decompress, leaveOpen: true);

		stream.CopyTo(output);
		return output.ToArray();
	}
}