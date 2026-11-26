import { BadRequestException, InternalServerErrorException } from '@nestjs/common';
import { HttpExceptionFilter } from './http-exception.filter';

describe('HttpExceptionFilter', () => {
  const host = () => {
    const json = jest.fn();
    const status = jest.fn().mockReturnValue({ json });
    return {
      json,
      status,
      argumentsHost: {
        switchToHttp: () => ({ getResponse: () => ({ status }) }),
      } as never,
    };
  };

  it('does not leak an unexpected error message to the client', () => {
    const filter = new HttpExceptionFilter();
    const h = host();

    filter.catch(new Error('connect ECONNREFUSED 10.0.0.5:5432'), h.argumentsHost);

    expect(h.status).toHaveBeenCalledWith(500);
    expect(h.json).toHaveBeenCalledWith(
      expect.objectContaining({ statusCode: 500, message: 'Internal server error' }),
    );
  });

  it('does not leak database detail from a 500 HttpException', () => {
    const filter = new HttpExceptionFilter();
    const h = host();

    filter.catch(
      new InternalServerErrorException('relation "dive_logs" does not exist'),
      h.argumentsHost,
    );

    expect(h.json).toHaveBeenCalledWith(
      expect.objectContaining({ statusCode: 500, message: 'Internal server error' }),
    );
  });

  it('keeps client-facing 4xx messages', () => {
    const filter = new HttpExceptionFilter();
    const h = host();

    filter.catch(new BadRequestException('page must be at least 1'), h.argumentsHost);

    expect(h.json).toHaveBeenCalledWith(
      expect.objectContaining({ statusCode: 400, message: 'page must be at least 1' }),
    );
  });
});
